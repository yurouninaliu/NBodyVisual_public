__kernel void add_one(const int x, __global int* out)
{
    out[0] = x + 1;
}