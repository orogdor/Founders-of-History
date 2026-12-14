extends RefCounted

# Consumption only. Recipes, recruitment and era payments have their own costs.
const SCALE := .5
const PER_RESIDENT_MINUTE := .6 * SCALE
const PER_RECOVERY := 1. * SCALE # per 12 restored health
