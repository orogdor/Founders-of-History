extends "res://scripts/movement_layer.gd"

## Only pure, independent work goes on the device. Callers apply the results in
## simulation order and never store a GPU resource in a save or a city dictionary.
enum { WORK, HOUSEHOLDS, TREES, COURTYARDS, ROUTES }
const NAMES := ["production", "households", "forest", "plots", "trade"]
const LIMIT := 65536
const KERNEL := """
#version 450
layout(local_size_x=64) in;
layout(set=0,binding=0,std430) readonly buffer Source { int src[]; };
layout(set=0,binding=1,std430) writeonly buffer Target { ivec4 dst[]; };
layout(push_constant,std430) uniform Job { int op; int n; int k; int pad; } job;

// Shift minutes in a 1440 minute day, excluding lunch. Input is relative
// to the same midnight, shifted forward to avoid negative integer division.
int worked(int t) {
	int clock = t % 1440;
	return (t/1440)*480 + clamp(clock-480,0,240) + clamp(clock-780,0,240);
}
void main() {
	int i=int(gl_GlobalInvocationID.x);
	if(i>=job.n) return;
	if(job.op==0) {
		int a=src[4*i], b=src[4*i+1];
		if(src[4*i+3]>0) {
			// Crop row: seasonal baseline in ppm, precipitation and snow in 1/10000.
			int crop=clamp(1000000+a+b*(30000-7*src[4*i+2])/10000,920000,1080000);
			dst[i]=ivec4(0,0,crop,crop*src[4*i+3]);
			return;
		}
		dst[i]=ivec4(worked(b)-worked(a),worked(a+1)-worked(a),worked(b+1)-worked(b),0);
	} else if(job.op==1) {
		int people=src[i+3];
		dst[i]=ivec4(people*src[0],people*src[1],people*src[2],0);
	} else if(job.op==2 || job.op==3) {
		ivec2 p=ivec2(src[2*i],src[2*i+1]);
		int nearby=0, ideal=0, uncertain=0;
		for(int j=0;j<job.k;++j) {
			int at=2*(job.n+j);
			ivec2 d=abs(p-ivec2(src[at],src[at+1]));
			int m=max(d.x,d.y);
			// Coordinates rounded to millimetres. Let the original CPU predicate
			// resolve a narrow band around every strict/inclusive threshold.
			if(job.op==2) {
				if(abs(m-9000)<=2) uncertain=1;
				if(m<9000) { ++nearby; if(nearby==4) break; }
			} else if(m<=20003) {
				int sq=d.x*d.x+d.y*d.y;
				if(abs(sq-110250000)<130000 || abs(sq-400000000)<130000 ||
				   abs(sq-144000000)<130000 || abs(sq-289000000)<130000) uncertain=1;
				if(sq>=110250000 && sq<=400000000) ++nearby;
				if(sq>=144000000 && sq<=289000000) ++ideal;
			}
		}
		dst[i]=ivec4(nearby,ideal,uncertain,0);
	} else {
		// Rows are departure stops, columns destinations. Costs in 1/10000 s.
		int a=(i/job.k)*7, b=(i%job.k)*7;
		int land=abs(src[a]-src[b])+abs(src[a+1]-src[b+1]);
		int sea=src[a+4]*src[b+4]==0 ? -1 :
			abs(src[a+2]-src[b+2])+abs(src[a+3]-src[b+3]);
		dst[i]=ivec4(land,sea,src[b+5]*10000+src[b+6]*35,0);
	}
}
"""

static var active: RefCounted
var enabled := true
var attempted := false
var verified := {}
var rows := {}
var dispatches := 0

func start() -> void:
	active = self

func stop() -> void:
	if active == self: active = null
	free_gpu()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: super.free_gpu()

## One upload, one dispatch and one readback per batch. A failed operation
## returns an empty result so the caller can run its original CPU code.
static func run(op:int, data:PackedInt32Array, count:int, k:int=0) -> PackedInt32Array:
	if active == null or not Thread.is_main_thread() or not active.enabled or count<=0 or count>LIMIT or data.size()>LIMIT*4:
		return PackedInt32Array()
	if (op==TREES or op==COURTYARDS) and (k>16384 or k*count>16777216):
		return PackedInt32Array()
	return active.dispatch(op,data,count,k)

func dispatch(op:int, data:PackedInt32Array, count:int, k:int) -> PackedInt32Array:
	if not attempted:
		attempted=true
		if create_compute(KERNEL,[LIMIT*4,LIMIT*4]): backend="gpu"
	if backend!="gpu": return PackedInt32Array()
	var bytes:=data.to_byte_array()
	if rd.buffer_update(buffers[0],0,bytes.size(),bytes)!=OK:
		return failed(op)
	var list:=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list,pipeline)
	rd.compute_list_bind_uniform_set(list,uniform_set,0)
	var params:=PackedInt32Array([op,count,k,0]).to_byte_array()
	rd.compute_list_set_push_constant(list,params,params.size())
	rd.compute_list_dispatch(list,(count+63)/64,1,1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	var result:=rd.buffer_get_data(buffers[1],0,count*16).to_int32_array()
	if result.size()!=count*4: return failed(op)
	if not verified.has(op):
		if not matches(op,data,result,count,k): return failed(op)
		verified[op]=true
	rows[NAMES[op]]=int(rows.get(NAMES[op],0))+count
	dispatches+=1
	return result

func failed(op:int) -> PackedInt32Array:
	push_warning("Economy compute failed: "+NAMES[op]+". Continuing on CPU.")
	free_gpu()
	return PackedInt32Array()

static func crop_ppm(season:int,rain:int,snow:int)->int:
	return clampi(1000000+season+rain*(30000-7*snow)/10000,920000,1080000)

static func minutes(t:int)->int:
	var clock:=t%1440
	return (t/1440)*480+clampi(clock-480,0,240)+clampi(clock-780,0,240)

## Verify a bounded set spanning the first batch of each operation.
static func matches(op:int,d:PackedInt32Array,r:PackedInt32Array,count:int,k:int)->bool:
	for sample in mini(count,64):
		var i:=sample*(count-1)/maxi(1,mini(count,64)-1)
		var a:=i*4
		match op:
			WORK:
				if d[a+3]>0:
					var crop:=crop_ppm(d[a],d[a+1],d[a+2])
					if r[a+2]!=crop or r[a+3]!=crop*d[a+3]:return false
					continue
				var lo:=d[a]
				var hi:=d[a+1]
				if r[a]!=minutes(hi)-minutes(lo) or r[a+1]!=minutes(lo+1)-minutes(lo) or r[a+2]!=minutes(hi+1)-minutes(hi):return false
			HOUSEHOLDS:
				for j in 3:
					if r[a+j]!=d[i+3]*d[j]:return false
			TREES,COURTYARDS:
				var nearby:=0
				var ideal:=0
				var uncertain:=0
				for j in k:
					var b:=2*(count+j)
					var dx:=absi(d[2*i]-d[b])
					var dz:=absi(d[2*i+1]-d[b+1])
					var m:=maxi(dx,dz)
					if op==TREES:
						if absi(m-9000)<=2:uncertain=1
						if m<9000:nearby+=1
						if nearby==4:break
					elif m<=20003:
						var sq:=dx*dx+dz*dz
						if absi(sq-110250000)<130000 or absi(sq-400000000)<130000 or absi(sq-144000000)<130000 or absi(sq-289000000)<130000:uncertain=1
						if sq>=110250000 and sq<=400000000:nearby+=1
						if sq>=144000000 and sq<=289000000:ideal+=1
				if r[a]!=nearby or r[a+1]!=ideal or r[a+2]!=uncertain:return false
			ROUTES:
				var x:=(i/k)*7
				var y:=(i%k)*7
				var sea:=absi(d[x+2]-d[y+2])+absi(d[x+3]-d[y+3]) if d[x+4]*d[y+4]!=0 else -1
				if r[a]!=absi(d[x]-d[y])+absi(d[x+1]-d[y+1]) or r[a+1]!=sea or r[a+2]!=d[y+5]*10000+d[y+6]*35:return false
	return true

static func available()->bool:
	return active!=null and Thread.is_main_thread() and active.enabled and (not active.attempted or active.backend=="gpu")
