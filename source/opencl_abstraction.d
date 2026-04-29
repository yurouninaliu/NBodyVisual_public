module opencl_abstraction;

import std.stdio;
import std.array;

import bindbc.opencl;
import loader = bindbc.loader.sharedlib;

bool LoadOpenCLLib()
{
    writeln("-".replicate(45));
    writeln("OpenCL Setup  ".replicate(3));
    writeln("-".replicate(45));

    auto ret = loadOpenCL();
    if (ret != clSupport)
    {
        foreach (info; loader.errors) writeln(info.error, info.message);
        writeln("This application requires OpenCL.");
        return false;
    }

    cl_uint n = 0;
    clGetPlatformIDs(0, null, &n);
    writeln("OpenCL platforms found: ", n);
    return n > 0;
}