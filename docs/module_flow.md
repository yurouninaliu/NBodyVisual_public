# NBodyVisual Module Flow

## Runtime flow (overview)

```mermaid
flowchart TB
  start["app.d main()"]
  init["Initialize OpenCL + GTK"]
  settings["SimulationSettings (app_support)"]
  ui_loop["UI events (app_gui)"]
  integrator["Integrator thread(opencl_compute)"]
  shared_buf["Shared latestBodies buffer"]
  graphics_loop["Graphics loop (graphics_app)"]
  render["Render frame"]

  start --> init --> settings
  settings --> ui_loop --> settings
  settings --> integrator --> shared_buf
  shared_buf --> graphics_loop --> render
  settings --> graphics_loop
```

## Runtime detail: UI events

```mermaid
flowchart TB
  ui_loop["UI events (app_gui)"]
  add_planet["Add/remove planets"]
  add_rocks["Add/remove rock fields"]
  pause_toggle["Pause/Resume"]
  speed_update["Update speed"]
  settings["SimulationSettings"]

  ui_loop --> add_planet --> settings
  ui_loop --> add_rocks --> settings
  ui_loop --> pause_toggle --> settings
  ui_loop --> speed_update --> settings
```

## Runtime detail: Integrator thread

```mermaid
flowchart TB
  integrator["Integrator thread"]
  build_bodies["Build BodyCL list"]
  orbit_calc["orbitalStateFromElements()"]
  leapfrog["runLeapfrogNBodyStep()"]
  publish["Publish latestBodies"]
  pause_loop["Pause loop (sleep)"]
  settings["SimulationSettings"]

  integrator --> build_bodies --> orbit_calc --> leapfrog --> publish --> leapfrog
  settings --> pause_loop --> leapfrog
```

## Runtime detail: Graphics loop

```mermaid
flowchart TB
  graphics_loop["Graphics loop"]
  setup_scene["SetupScene()"]
  pump_gtk["Pump GTK events"]
  read_shared["Read latestBodies buffer"]
  update_planets["Update planet meshes"]
  update_trails["Update trail vertices"]
  update_rocks["Update rocks"]
  camera_input["Camera input"]
  render["Renderer.Render()"]
  sleep_frame["Frame delay"]
  check_state["Check whether to restart or exit"]

  graphics_loop --> setup_scene --> pump_gtk --> camera_input
  camera_input --> read_shared --> update_planets --> update_trails --> update_rocks 
  update_rocks  -->  render --> sleep_frame --> check_state --> pump_gtk
```

## Top-level app wiring

```mermaid
flowchart LR
  app["app.d (module: app)"]
  app_gui["app_gui.d (module: app_gui)"]
  app_support["app_support.d (module: app_support)"]
  graphics_app["graphics_app.d (module: graphics_app)"]
  opencl_abstraction["opencl_abstraction.d"]
  opencl_compute["opencl_compute.d"]

  app --> app_gui
  app --> app_support
  app --> graphics_app
  app --> opencl_abstraction
  app --> opencl_compute

  app_gui --> app_support
```

## GUI & simulation support

```mermaid
flowchart TB
  app_gui["app_gui.d"]
  gtk["GTK (gtk.*)"]
  app_support["app_support.d"]
  opencl_compute["opencl_compute.d"]
  linear["linear/package.d"]

  app_gui --> gtk
  app_gui --> app_support
  app_support --> opencl_compute
  app_support --> linear
```

## Rendering pipeline

```mermaid
flowchart TB
  subgraph platform["Platform"]
    direction TB
    sdl_abstraction["sdl_abstraction.d"]
    opengl_abstraction["opengl_abstraction.d"]
  end

  subgraph geometry["Geometry"]
    direction TB
    objgeometry["geometry/objgeometry.d"]
    surface["geometry/surface.d"]
  end

  subgraph materials["Materials"]
    direction TB
    material["material/material.d"]
    texturematerial["material/texturematerial.d"]
  end

  subgraph core_engine["Core Engine"]
    direction TB
    camera["core/camera.d"]
    pipeline["core/pipeline.d"]
    uniform["core/uniform.d"]
    mesh["core/mesh.d"]
    instancemesh["core/instancemesh.d"]
    scene["core/scene.d"]
    renderer["core/renderer.d"]
  end

  subgraph math["Math"]
    direction TB
    linear["linear/package.d"]
  end

  subgraph trail["Trail Rendering"]
    direction TB
    trail_rendering["trail_rendering.d"]
  end

  graphics_app["graphics_app.d"]

  platform --> graphics_app
  geometry --> graphics_app
  materials --> graphics_app
  core_engine --> graphics_app
  math --> graphics_app
  trail --> graphics_app

  trail_rendering --> scene
  trail_rendering --> surface
  trail_rendering --> material
  trail_rendering --> uniform
  trail_rendering --> linear
```

## Platform + BindBC bindings

```mermaid
flowchart TB
  opencl_abstraction["opencl_abstraction.d"]
  opencl_compute["opencl_compute.d"]
  sdl_abstraction["sdl_abstraction.d"]
  opengl_abstraction["opengl_abstraction.d"]
  graphics_debug["graphics_debug.d"]
  bindbc_opencl["bindbc.opencl"]
  bindbc_opengl["bindbc.opengl"]
  bindbc_sdl["bindbc.sdl"]

  opencl_abstraction --> bindbc_opencl
  opencl_compute --> bindbc_opencl
  sdl_abstraction --> bindbc_sdl
  opengl_abstraction --> bindbc_opengl
  graphics_debug --> bindbc_opengl
```

## Linear algebra module exports

```mermaid
flowchart TB
  linear["linear/package.d"]
  vec["linear/vec.d"]
  mat["linear/mat.d"]
  utility["linear/utility.d"]

  linear --> vec
  linear --> mat
  linear --> utility
```
