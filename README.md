# My Little Pizzeria 3D (Godot 4.7.2 Android)

A cozy, walk-around 3D pizzeria simulation game built for **Android** using **Godot 4.7.2-stable** and **Blender Python (`bpy`)** procedural 3D models, with automated APK compilation via **GitHub Actions**.

## Features
- **Walk-Around Joystick Controls:** Floating dynamic virtual joystick anywhere on screen (plus WASD / Arrow keys on desktop).
- **Dual Camera Modes:** Switch live between **3rd-Person Follow-Cam** (*Pizza Ready!* style) and **1st-Person POV** (with right-side drag look and pizzas visible in your hands!).
- **Complete Tycoon Loop:**
  - Grab freshly baked pizzas straight from wood-fired brick ovens and carry a swaying visual stack.
  - Serve walk-in takeaway queues at the counter and hungry diners at tables.
  - Collect flying stacks of cash and step onto glowing unlock pads to expand with **Brick Oven #2**, **Tables 2–4**, **VIP Decor**, and **AI Helpers** (Waiter & Baker).
  - Upgrade Chef Speed, Carry Stack Capacity, Oven Bake Speed, and Artisan Pizza Price with persistent JSON saves.
- **Blender Python (`bpy`) 3D Pipeline:** `tools/generate_models.py` builds and exports 11 stylized `.glb` assets directly into `assets/models/` automatically inside CI.
- **Zero-Asset Procedural SFX:** Built-in GDScript audio synthesizer for pickups, oven chimes, cash stacks, and unlock fanfares.

## Download APK
Open the **[Releases](../../releases)** page (or the latest **Actions** workflow run) to download `MyLittlePizzeria.apk` and install it directly on Android.

## Local Development
1. Generate 3D models (optional — procedural fallbacks are built in):
   ```bash
   blender --background --factory-startup --python tools/generate_models.py
   ```
2. Open `project.godot` in **Godot 4.7.2-stable** and press **Play**.
