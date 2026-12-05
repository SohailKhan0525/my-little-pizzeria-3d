"""
Blender Python (bpy) procedural 3D asset generator for My Little Pizzeria 3D.
Compatible with Blender 4.2+ LTS in headless (--background) mode.
Builds and exports 11 stylized GLB models directly to assets/models/.
"""

import math
import os
import bpy
import bmesh
from mathutils import Euler, Matrix

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.dirname(SCRIPT_DIR)
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, roughness=0.55, metallic=0.0, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission is not None and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def _finish_mesh(bm, name, mat, smooth=True):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if smooth and len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def add_box(name, size, loc, mat, rot=(0.0, 0.0, 0.0), bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel,
            segments=2,
            affect='EDGES',
            clamp_overlap=True,
        )
    if any(abs(r) > 1e-6 for r in rot):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot).to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return _finish_mesh(bm, name, mat, smooth=(bevel > 0.0))


def add_sphere(name, radius, loc, mat, scale=(1.0, 1.0, 1.0), u=18, v=12):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=radius)
    if scale != (1.0, 1.0, 1.0):
        bmesh.ops.scale(bm, vec=scale, verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return _finish_mesh(bm, name, mat, smooth=True)


def add_cyl(name, r_bottom, r_top, depth, loc, mat, rot=(0.0, 0.0, 0.0), segs=20):
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=r_bottom,
        radius2=r_top,
        depth=depth,
    )
    if any(abs(r) > 1e-6 for r in rot):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot).to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return _finish_mesh(bm, name, mat, smooth=True)


def add_torus(name, major_r, minor_r, loc, mat, major_segs=26, minor_segs=10):
    bm = bmesh.new()
    rings = []
    for i in range(major_segs):
        theta = (2.0 * math.pi * i) / major_segs
        cos_t, sin_t = math.cos(theta), math.sin(theta)
        ring = []
        for j in range(minor_segs):
            phi = (2.0 * math.pi * j) / minor_segs
            r = major_r + minor_r * math.cos(phi)
            x = r * cos_t + loc[0]
            y = r * sin_t + loc[1]
            z = minor_r * math.sin(phi) + loc[2]
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)
    bm.verts.ensure_lookup_table()
    for i in range(major_segs):
        ni = (i + 1) % major_segs
        for j in range(minor_segs):
            nj = (j + 1) % minor_segs
            bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _finish_mesh(bm, name, mat, smooth=True)


def export_glb(filename, objects):
    for obj in bpy.context.scene.objects:
        obj.select_set(False)
    for obj in objects:
        obj.select_set(True)
    if objects:
        bpy.context.view_layer.objects.active = objects[0]
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials='EXPORT',
    )
    print(f"[bpy] Exported {out_path} ({os.path.getsize(out_path)} bytes)")


def build_chibi_character(outfit_color, apron_color, hat_style, hair_color, accent_color):
    objs = []
    m_skin = make_mat("Skin", (0.95, 0.76, 0.62), roughness=0.65)
    m_outfit = make_mat("Outfit", outfit_color, roughness=0.6)
    m_apron = make_mat("Apron", apron_color, roughness=0.65)
    m_pants = make_mat("Pants", (0.18, 0.22, 0.30), roughness=0.75)
    m_shoe = make_mat("Shoe", (0.28, 0.16, 0.10), roughness=0.55)
    m_eye = make_mat("Eye", (0.08, 0.08, 0.10), roughness=0.2)
    m_blush = make_mat("Blush", (0.94, 0.50, 0.48), roughness=0.7)
    m_hair = make_mat("Hair", hair_color, roughness=0.7)
    m_accent = make_mat("Accent", accent_color, roughness=0.45)

    # Shoes & legs (Z-up in Blender, facing -Y so glTF export faces +Z in Godot)
    for side in (-1, 1):
        x = side * 0.14
        objs.append(add_box(f"Shoe_{side}", (0.16, 0.24, 0.11), (x, -0.03, 0.055), m_shoe, bevel=0.03))
        objs.append(add_cyl(f"Leg_{side}", 0.075, 0.085, 0.34, (x, 0.0, 0.26), m_pants))

    # Torso
    objs.append(add_cyl("Torso", 0.27, 0.22, 0.52, (0.0, 0.0, 0.66), m_outfit))
    objs.append(add_box("ApronFront", (0.36, 0.08, 0.44), (0.0, -0.22, 0.62), m_apron, bevel=0.02))

    # Neckerchief / Bow tie accent
    objs.append(add_torus("Collar", 0.16, 0.045, (0.0, 0.0, 0.92), m_accent))
    objs.append(add_box("AccentKnot", (0.14, 0.07, 0.09), (0.0, -0.18, 0.90), m_accent, bevel=0.02))

    # Arms slightly angled forward to carry pizza stacks
    for side in (-1, 1):
        objs.append(
            add_cyl(
                f"Arm_{side}",
                0.068,
                0.078,
                0.38,
                (side * 0.31, -0.11, 0.72),
                m_outfit,
                rot=(0.75, 0.0, side * -0.2),
            )
        )
        objs.append(add_sphere(f"Hand_{side}", 0.075, (side * 0.28, -0.26, 0.62), m_skin))

    # Head
    objs.append(add_sphere("Head", 0.28, (0.0, 0.0, 1.19), m_skin, scale=(1.0, 0.96, 0.98)))

    # Face features (front is -Y in Blender -> +Z in Godot)
    for side in (-1, 1):
        objs.append(add_sphere(f"Eye_{side}", 0.036, (side * 0.10, -0.25, 1.22), m_eye))
        objs.append(add_sphere(f"Blush_{side}", 0.042, (side * 0.16, -0.22, 1.15), m_blush, scale=(1.2, 0.4, 0.7)))

    if hat_style == "chef":
        # Chef mustache + classic white toque hat
        for side in (-1, 1):
            objs.append(
                add_sphere(
                    f"Mustache_{side}",
                    0.05,
                    (side * 0.055, -0.265, 1.13),
                    m_hair,
                    scale=(1.4, 0.6, 0.65),
                )
            )
        m_hat = make_mat("Toque", (0.98, 0.98, 0.99), roughness=0.5)
        objs.append(add_cyl("ToqueBand", 0.24, 0.25, 0.16, (0.0, 0.0, 1.46), m_hat))
        for ang_i in range(5):
            a = (2.0 * math.pi * ang_i) / 5.0
            objs.append(
                add_sphere(
                    f"ToquePuff_{ang_i}",
                    0.16,
                    (math.cos(a) * 0.11, math.sin(a) * 0.11, 1.60),
                    m_hat,
                )
            )
        objs.append(add_sphere("ToqueCenter", 0.18, (0.0, 0.0, 1.65), m_hat))
    elif hat_style == "cap":
        m_cap = make_mat("Cap", apron_color, roughness=0.55)
        objs.append(add_sphere("CapDome", 0.27, (0.0, 0.01, 1.32), m_cap, scale=(1.02, 1.04, 0.68)))
        objs.append(add_box("CapBrim", (0.34, 0.22, 0.04), (0.0, -0.22, 1.34), m_cap, bevel=0.015))
    else:
        # Customer hair cap
        objs.append(add_sphere("HairTop", 0.29, (0.0, 0.03, 1.27), m_hair, scale=(1.03, 1.03, 0.84)))
        objs.append(add_sphere("HairBang", 0.12, (-0.11, -0.20, 1.37), m_hair, scale=(1.3, 0.7, 0.6)))

    return objs


def gen_chef_player():
    clear_scene()
    objs = build_chibi_character(
        outfit_color=(0.97, 0.96, 0.94),
        apron_color=(0.94, 0.92, 0.88),
        hat_style="chef",
        hair_color=(0.24, 0.14, 0.08),
        accent_color=(0.86, 0.18, 0.16),
    )
    export_glb("chef_player.glb", objs)


def gen_customer():
    clear_scene()
    objs = build_chibi_character(
        outfit_color=(0.25, 0.58, 0.86),
        apron_color=(0.95, 0.86, 0.35),
        hat_style="hair",
        hair_color=(0.30, 0.18, 0.10),
        accent_color=(0.95, 0.45, 0.25),
    )
    export_glb("customer.glb", objs)


def gen_helper_staff():
    clear_scene()
    objs = build_chibi_character(
        outfit_color=(0.96, 0.96, 0.96),
        apron_color=(0.16, 0.62, 0.36),
        hat_style="cap",
        hair_color=(0.20, 0.14, 0.10),
        accent_color=(0.12, 0.12, 0.14),
    )
    export_glb("helper_staff.glb", objs)


def gen_brick_oven():
    clear_scene()
    objs = []
    m_stone = make_mat("Stone", (0.78, 0.74, 0.68), roughness=0.85)
    m_brick = make_mat("Terracotta", (0.76, 0.32, 0.19), roughness=0.78)
    m_dark = make_mat("OvenDark", (0.10, 0.07, 0.06), roughness=0.95)
    m_iron = make_mat("CastIron", (0.16, 0.16, 0.18), roughness=0.45, metallic=0.75)
    m_wood = make_mat("OakWood", (0.52, 0.31, 0.16), roughness=0.72)
    m_fire = make_mat(
        "OvenFire",
        (1.0, 0.48, 0.08),
        roughness=0.2,
        emission=(1.0, 0.42, 0.05),
        emission_strength=4.5,
    )

    # Pedestal & hearth counter
    objs.append(add_box("BasePlinth", (1.80, 1.55, 0.82), (0.0, 0.0, 0.41), m_stone, bevel=0.04))
    objs.append(add_box("HearthSlab", (1.96, 1.72, 0.14), (0.0, -0.04, 0.88), m_stone, bevel=0.03))

    # Firewood logs tucked in lower niche
    objs.append(add_box("LogNiche", (1.10, 0.35, 0.42), (0.0, -0.64, 0.28), m_dark))
    for i in range(4):
        objs.append(
            add_cyl(
                f"Log_{i}",
                0.08,
                0.08,
                0.55,
                (-0.32 + i * 0.21, -0.68, 0.20),
                m_wood,
                rot=(math.pi / 2.0, 0.0, 0.0),
                segs=10,
            )
        )

    # Terracotta brick dome
    objs.append(add_sphere("BrickDome", 0.84, (0.0, 0.05, 1.00), m_brick, scale=(1.0, 0.94, 0.92), u=22, v=14))
    # Stone arch tunnel facing -Y (+Z in Godot)
    objs.append(add_box("ArchSurround", (0.86, 0.56, 0.62), (0.0, -0.66, 1.24), m_stone, bevel=0.06))
    objs.append(add_box("OvenMouth", (0.60, 0.52, 0.42), (0.0, -0.72, 1.18), m_dark, bevel=0.04))

    # Glowing coals / flame core
    objs.append(add_sphere("FireCore", 0.22, (0.0, -0.58, 1.08), m_fire, scale=(1.2, 0.7, 0.8)))
    objs.append(add_sphere("FireTongueL", 0.12, (-0.14, -0.60, 1.14), m_fire, scale=(0.8, 0.6, 1.3)))
    objs.append(add_sphere("FireTongueR", 0.12, (0.14, -0.60, 1.16), m_fire, scale=(0.8, 0.6, 1.2)))

    # Iron chimney flue
    objs.append(add_cyl("ChimneyPipe", 0.14, 0.13, 0.95, (0.0, -0.45, 2.02), m_iron))
    objs.append(add_cyl("ChimneyCap", 0.24, 0.08, 0.14, (0.0, -0.45, 2.54), m_iron))

    # Wooden front shelf
    objs.append(add_box("PrepLedge", (1.50, 0.42, 0.08), (0.0, -0.98, 0.85), m_wood, bevel=0.02))

    export_glb("brick_oven.glb", objs)


def gen_serving_counter():
    clear_scene()
    objs = []
    m_wood = make_mat("WarmOak", (0.58, 0.36, 0.19), roughness=0.65)
    m_marble = make_mat("CreamMarble", (0.95, 0.92, 0.86), roughness=0.25)
    m_brass = make_mat("Brass", (0.85, 0.66, 0.24), roughness=0.28, metallic=0.85)
    m_trim = make_mat("RedTrim", (0.82, 0.20, 0.18), roughness=0.5)
    m_screen = make_mat(
        "RegScreen",
        (0.18, 0.92, 0.45),
        roughness=0.2,
        emission=(0.18, 0.92, 0.45),
        emission_strength=1.8,
    )

    objs.append(add_box("CounterBody", (2.60, 0.92, 0.90), (0.0, 0.0, 0.45), m_wood, bevel=0.03))
    objs.append(add_box("CounterStripe", (2.64, 0.95, 0.12), (0.0, 0.0, 0.72), m_trim, bevel=0.015))
    objs.append(add_box("MarbleTop", (2.72, 1.04, 0.10), (0.0, 0.0, 0.95), m_marble, bevel=0.025))

    # Cash register on right end
    objs.append(add_box("RegisterBase", (0.46, 0.42, 0.16), (0.82, 0.02, 1.08), m_brass, bevel=0.02))
    objs.append(add_box("RegisterTop", (0.38, 0.28, 0.24), (0.82, 0.08, 1.24), m_brass, bevel=0.02))
    objs.append(add_box("RegisterDisplay", (0.28, 0.04, 0.11), (0.82, -0.07, 1.26), m_screen))

    # Pizza warmer tray on left end
    objs.append(add_box("TrayBase", (0.88, 0.72, 0.05), (-0.65, 0.0, 1.025), m_brass, bevel=0.015))

    export_glb("serving_counter.glb", objs)


def gen_dining_table():
    clear_scene()
    objs = []
    m_wood = make_mat("BistroWood", (0.42, 0.25, 0.14), roughness=0.65)
    m_cloth = make_mat("TableCloth", (0.96, 0.94, 0.90), roughness=0.72)
    m_red = make_mat("TableAccent", (0.84, 0.20, 0.18), roughness=0.65)
    m_gold = make_mat("CandleGlass", (0.98, 0.78, 0.28), roughness=0.25, emission=(1.0, 0.72, 0.22), emission_strength=1.5)

    # Pedestal & round tabletop
    objs.append(add_cyl("TableFoot", 0.34, 0.18, 0.08, (0.0, 0.0, 0.04), m_wood))
    objs.append(add_cyl("TablePole", 0.07, 0.07, 0.72, (0.0, 0.0, 0.42), m_wood))
    objs.append(add_cyl("TableTop", 0.72, 0.72, 0.08, (0.0, 0.0, 0.78), m_cloth, segs=24))
    objs.append(add_torus("TableRim", 0.72, 0.045, (0.0, 0.0, 0.78), m_red))
    objs.append(add_box("TableRunner", (1.36, 0.34, 0.09), (0.0, 0.0, 0.785), m_red, bevel=0.015))
    objs.append(add_cyl("Candle", 0.05, 0.05, 0.12, (0.0, 0.0, 0.88), m_gold, segs=12))

    # Two bistro chairs on -X and +X
    for side in (-1, 1):
        cx = side * 1.02
        objs.append(add_box(f"ChairSeat_{side}", (0.44, 0.44, 0.06), (cx, 0.0, 0.45), m_wood, bevel=0.015))
        objs.append(add_box(f"ChairCushion_{side}", (0.38, 0.38, 0.04), (cx, 0.0, 0.49), m_red, bevel=0.015))
        objs.append(add_box(f"ChairBack_{side}", (0.06, 0.44, 0.48), (cx + side * 0.20, 0.0, 0.72), m_wood, bevel=0.015))
        for lx in (-0.17, 0.17):
            for ly in (-0.17, 0.17):
                objs.append(add_cyl(f"ChairLeg_{side}_{lx}_{ly}", 0.025, 0.025, 0.44, (cx + lx, ly, 0.22), m_wood, segs=8))

    export_glb("dining_table.glb", objs)


def _build_pizza_base():
    objs = []
    m_crust = make_mat("Crust", (0.86, 0.60, 0.28), roughness=0.72)
    m_sauce = make_mat("Sauce", (0.78, 0.16, 0.11), roughness=0.45)
    m_cheese = make_mat("Cheese", (0.98, 0.86, 0.46), roughness=0.4)

    objs.append(add_cyl("DoughDisc", 0.27, 0.27, 0.032, (0.0, 0.0, 0.018), m_crust, segs=24))
    objs.append(add_torus("CrustRim", 0.265, 0.034, (0.0, 0.0, 0.036), m_crust, major_segs=24, minor_segs=8))
    objs.append(add_cyl("SauceLayer", 0.245, 0.245, 0.012, (0.0, 0.0, 0.038), m_sauce, segs=22))
    objs.append(add_cyl("CheeseLayer", 0.23, 0.23, 0.014, (0.0, 0.0, 0.048), m_cheese, segs=22))
    return objs


def gen_pizza_margherita():
    clear_scene()
    objs = _build_pizza_base()
    m_mozz = make_mat("Mozzarella", (0.99, 0.97, 0.90), roughness=0.32)
    m_basil = make_mat("Basil", (0.16, 0.58, 0.22), roughness=0.55)

    for i in range(6):
        a = (2.0 * math.pi * i) / 6.0
        objs.append(add_cyl(f"Mozz_{i}", 0.048, 0.044, 0.012, (math.cos(a) * 0.13, math.sin(a) * 0.13, 0.058), m_mozz, segs=12))
        objs.append(
            add_sphere(
                f"Basil_{i}",
                0.035,
                (math.cos(a + 0.5) * 0.11, math.sin(a + 0.5) * 0.11, 0.064),
                m_basil,
                scale=(1.4, 0.7, 0.25),
            )
        )
    export_glb("pizza_margherita.glb", objs)


def gen_pizza_pepperoni():
    clear_scene()
    objs = _build_pizza_base()
    m_pep = make_mat("Pepperoni", (0.68, 0.12, 0.10), roughness=0.38)
    m_basil = make_mat("Herb", (0.20, 0.56, 0.22), roughness=0.55)

    objs.append(add_cyl("PepCenter", 0.045, 0.045, 0.014, (0.0, 0.0, 0.060), m_pep, segs=12))
    for i in range(7):
        a = (2.0 * math.pi * i) / 7.0
        objs.append(add_cyl(f"Pep_{i}", 0.044, 0.044, 0.014, (math.cos(a) * 0.145, math.sin(a) * 0.145, 0.060), m_pep, segs=12))
    for i in range(3):
        a = (2.0 * math.pi * i) / 3.0 + 0.4
        objs.append(add_sphere(f"Herb_{i}", 0.025, (math.cos(a) * 0.08, math.sin(a) * 0.08, 0.065), m_basil, scale=(1.2, 0.7, 0.25)))
    export_glb("pizza_pepperoni.glb", objs)


def gen_pizza_box():
    clear_scene()
    objs = []
    m_box = make_mat("Cardboard", (0.96, 0.91, 0.82), roughness=0.78)
    m_red = make_mat("LogoRed", (0.84, 0.18, 0.16), roughness=0.5)
    m_green = make_mat("LogoGreen", (0.18, 0.60, 0.26), roughness=0.5)

    objs.append(add_box("BoxMain", (0.58, 0.58, 0.085), (0.0, 0.0, 0.0425), m_box, bevel=0.01))
    objs.append(add_box("StripeRed", (0.50, 0.10, 0.006), (0.0, -0.05, 0.088), m_red))
    objs.append(add_box("StripeGreen", (0.50, 0.06, 0.006), (0.0, 0.06, 0.088), m_green))
    export_glb("pizza_box.glb", objs)


def gen_cash_stack():
    clear_scene()
    objs = []
    m_bill = make_mat("DollarGreen", (0.20, 0.68, 0.30), roughness=0.5)
    m_band = make_mat("GoldBand", (0.94, 0.78, 0.22), roughness=0.35, metallic=0.4)

    objs.append(add_box("Bills", (0.40, 0.22, 0.11), (0.0, 0.0, 0.055), m_bill, bevel=0.015))
    objs.append(add_box("Band", (0.10, 0.235, 0.12), (0.0, 0.0, 0.055), m_band, bevel=0.008))
    export_glb("cash_stack.glb", objs)


def gen_pizzeria_plant():
    clear_scene()
    objs = []
    m_pot = make_mat("TerracottaPot", (0.76, 0.36, 0.22), roughness=0.72)
    m_soil = make_mat("Soil", (0.24, 0.15, 0.10), roughness=0.92)
    m_leaf1 = make_mat("LeafDark", (0.18, 0.52, 0.24), roughness=0.62)
    m_leaf2 = make_mat("LeafBright", (0.28, 0.66, 0.30), roughness=0.58)

    objs.append(add_cyl("PotBody", 0.22, 0.30, 0.44, (0.0, 0.0, 0.22), m_pot, segs=18))
    objs.append(add_torus("PotRim", 0.30, 0.038, (0.0, 0.0, 0.44), m_pot, major_segs=18, minor_segs=8))
    objs.append(add_cyl("SoilDisc", 0.27, 0.27, 0.04, (0.0, 0.0, 0.43), m_soil, segs=16))
    objs.append(add_sphere("BushMain", 0.34, (0.0, 0.0, 0.72), m_leaf1))
    objs.append(add_sphere("BushTop", 0.25, (0.05, -0.04, 1.00), m_leaf2))
    objs.append(add_sphere("BushSide", 0.22, (-0.18, 0.12, 0.84), m_leaf2))
    export_glb("pizzeria_plant.glb", objs)


def main():
    generators = [
        gen_chef_player,
        gen_customer,
        gen_helper_staff,
        gen_brick_oven,
        gen_serving_counter,
        gen_dining_table,
        gen_pizza_margherita,
        gen_pizza_pepperoni,
        gen_pizza_box,
        gen_cash_stack,
        gen_pizzeria_plant,
    ]
    for fn in generators:
        fn()
    print(f"[bpy] Successfully generated {len(generators)} GLB models in {OUT_DIR}")


if __name__ == "__main__":
    main()
