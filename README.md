# NBodyVisual

## How to run the program
After setting up the required dependencies, just run ```dub``` in the main directory.

On my mac, I run the following:
```
source ~/dlang/ldc-*/activate
export DYLD_FALLBACK_LIBRARY_PATH="$(brew --prefix)/lib:${DYLD_FALLBACK_LIBRARY_PATH:-}"
dub
```
In order to activate ldc and access libraries installed by Homebrew.