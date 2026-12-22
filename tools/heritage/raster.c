// Plan view of a square patch of triangles: nearest height, face normal,
// colour and piece number for every sample, then shade from the horizon.
// gcc -O3 -march=native -ffast-math -shared -fPIC raster.c -o raster.so -lm
#include <math.h>
#include <string.h>

void raster(const float *v, const int *tri, const float *rgb, const float *piece, int count,
            float metres, int size, float *z, float *nrm, float *col, float *ids) {
    const float k = size / metres;
    for (int i = 0; i < size * size; i++) z[i] = -1e9f;
    for (int t = 0; t < count; t++) {
        const float *a = v + 3 * tri[3 * t], *b = v + 3 * tri[3 * t + 1], *c = v + 3 * tri[3 * t + 2];
        // Rows run down the picture, y runs up the patch.
        float ax = a[0] * k, ay = size - a[1] * k, bx = b[0] * k, by = size - b[1] * k, cx = c[0] * k, cy = size - c[1] * k;
        float area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay);
        if (fabsf(area) < 1e-7f) continue;
        int x0 = (int)floorf(fminf(ax, fminf(bx, cx))), x1 = (int)ceilf(fmaxf(ax, fmaxf(bx, cx)));
        int y0 = (int)floorf(fminf(ay, fminf(by, cy))), y1 = (int)ceilf(fmaxf(ay, fmaxf(by, cy)));
        if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0; if (x1 > size) x1 = size; if (y1 > size) y1 = size;
        float ux = b[0] - a[0], uy = b[1] - a[1], uz = b[2] - a[2], wx = c[0] - a[0], wy = c[1] - a[1], wz = c[2] - a[2];
        float nx = uy * wz - uz * wy, ny = uz * wx - ux * wz, nz = ux * wy - uy * wx;
        float l = sqrtf(nx * nx + ny * ny + nz * nz);
        if (l < 1e-14f) continue;
        if (nz < 0) l = -l;
        nx /= l; ny /= l; nz /= l;
        float inv = 1.f / area;
        for (int y = y0; y < y1; y++) for (int x = x0; x < x1; x++) {
            float px = x + .5f, py = y + .5f;
            float wb = ((px - ax) * (cy - ay) - (cx - ax) * (py - ay)) * inv;
            float wc = ((bx - ax) * (py - ay) - (px - ax) * (by - ay)) * inv;
            if (wb < 0 || wc < 0 || wb + wc > 1) continue;
            float h = a[2] + wb * uz + wc * wz;
            int i = y * size + x;
            if (h <= z[i]) continue;
            z[i] = h;
            nrm[3 * i] = nx; nrm[3 * i + 1] = ny; nrm[3 * i + 2] = nz;
            memcpy(col + 3 * i, rgb + 3 * t, 12);
            ids[i] = piece[t];
        }
    }
}

// Share of the sky seen from each sample of a repeating height field.
void sky(const float *z, int size, float metres, float reach, int directions, int steps, float *out) {
    const float px = metres / size;
    for (int y = 0; y < size; y++) for (int x = 0; x < size; x++) {
        float h = z[y * size + x], sum = 0;
        float spin = fmodf((x * 0.7548777f + y * 0.5698403f), 1.f);
        for (int d = 0; d < directions; d++) {
            float a = 6.2831853f * (d + spin) / directions, dx = cosf(a), dy = sinf(a), slope = 0;
            for (int s = 1; s <= steps; s++) {
                float r = reach * powf((s - .5f * spin) / steps, 1.8f) + px;
                int ix = (int)(x + dx * r / px + size * 4) % size, iy = (int)(y + dy * r / px + size * 4) % size;
                float g = (z[iy * size + ix] - h) / r;
                if (g > slope) slope = g;
            }
            sum += 1.f / (1.f + slope * slope);
        }
        out[y * size + x] = sum / directions;
    }
}
