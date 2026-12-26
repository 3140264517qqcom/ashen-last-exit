"""Build characters and first-person hands for Ashen Last Exit in Blender.

Outputs:
    assets/models/echo.glb        the "Echo" stalker, articulated primitives
    assets/models/xiaoman.glb     companion, Su Xiaoman
    assets/models/linqi.glb       protagonist Lin Qi (key art / cinematics)
    assets/models/fp_hands.glb    first-person flashlight arm (right hand)
    art_source/AshenLastExit/AshenLastExit_characters.blend
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import bpy
from mathutils import Vector
from bl_helpers import *  # noqa

scene = reset()
C_ECHO = new_collection("ECHO")
C_XM = new_collection("XIAOMAN")
C_LQ = new_collection("LINQI")
C_FP = new_collection("FP_HANDS")

# Materials -----------------------------------------------------------------
ECHO_SKIN = image_mat("ChEchoSkin", "echo_skin.png", "texture", rough=0.62)
SPORE_TIS = image_mat("ChSporeTissue", "spore_tissue.png", "texture", rough=0.7)
CLOTH_DARK = image_mat("ChClothDark", "cloth_dark.png", "texture", rough=0.88)
CLOTH_YELLOW = image_mat("ChClothYellow", "cloth_yellow.png", "texture", rough=0.82)
CLOTH_ORANGE = image_mat("ChClothOrange", "cloth_orange.png", "texture", rough=0.76)
SKIN_WARM = image_mat("ChSkinWarm", "skin_warm.png", "texture", rough=0.68)
HAIR = solid("ChHair", "#171b1e", 0.45)
HAIR_HI = solid("ChHairHi", "#2c3031", 0.42)
SPORE_GLOW = solid("ChSporeGlow", "#ffc06b", 0.25, 0.0, "#ff862d", 7.0)
POD_DIM = solid("ChSporePodDim", "#ffd08a", 0.35, 0.0, "#ff9b3e", 3.0)
MAW = solid("ChMaw", "#070809", 0.93)
BONE = solid("ChBone", "#bfb8a4", 0.56)
STEEL = solid("ChSteel", "#778581", 0.34, 0.75)
DARK_METAL = solid("ChDarkMetal", "#222d30", 0.44, 0.62)
RUBBER = solid("ChRubber", "#0d1113", 0.85)
SILVER = solid("ChReflectiveSilver", "#b8c1b9", 0.34, 0.25, "#b8c1b9", 0.18)
TEAL = solid("ChTealPack", "#274c4e", 0.8)
TEAL_DARK = solid("ChTealDark", "#193537", 0.8)
BOOT = solid("ChBoot", "#222627", 0.6)
BANDAGE = solid("ChBandage", "#c8c0aa", 0.9)
WOUND = solid("ChWound", "#78372d", 0.7, 0.0, "#b13b2d", 0.5)
RED_STRING = solid("ChRedString", "#c23e2d", 0.6)
EYE_DARK = solid("ChEyeDark", "#101112", 0.22)
EYE_WHITE = solid("ChEyeWhite", "#ebe5d8", 0.3, 0.0, "#ebe5d8", 0.4)
LIP = solid("ChLip", "#6d3c37", 0.55)
BLUSH = solid("ChBlush", "#b77570", 0.85)
BUNNY = solid("ChBunny", "#ddd5c3", 0.9)
BUNNY_PINK = solid("ChBunnyPink", "#b88782", 0.85)
LENS = solid("ChFlashLens", "#fff1c9", 0.2, 0.0, "#ffd79e", 9.0)


# ===========================================================================
# ECHO — The stalker
# ===========================================================================
def build_echo():
    c = C_ECHO
    root = new_empty("Echo", c)
    hips = new_empty("Hips", c, parent=root, local=(0, 1.05, 0))
    sphere("Echo_Pelvis", (0, 0, 0), (0.245, 0.20, 0.175), CLOTH_DARK, c, parent=hips, segments=16, rings=9)
    # ragged waist wraps
    for i in range(7):
        a = i * math.tau / 7 + 0.2
        bx, bz = math.cos(a) * 0.21, math.sin(a) * 0.155
        length = 0.26 + (i % 3) * 0.09
        tx, tz = math.cos(a) * (0.27 + 0.03 * (i % 2)), math.sin(a) * 0.2
        cone(f"Echo_Rag_{i}", (bx, -0.03, bz), (tx, -0.05 - length, tz), 0.072, CLOTH_DARK, c, parent=hips, radius_tip=0.025, segments=6)

    torso = new_empty("Torso", c, parent=hips, local=(0, 0.02, 0))
    sphere("Echo_Belly", (0, 0.06, 0.025), (0.18, 0.23, 0.145), ECHO_SKIN, c, parent=torso)
    sphere("Echo_Chest", (0, 0.38, 0.025), (0.295, 0.42, 0.19), ECHO_SKIN, c, parent=torso)
    sphere("Echo_ShoulderL", (-0.30, 0.546, 0.01), (0.155, 0.16, 0.17), ECHO_SKIN, c, parent=torso)
    sphere("Echo_ShoulderR", (0.30, 0.546, 0.01), (0.155, 0.16, 0.17), ECHO_SKIN, c, parent=torso)
    # protruding ribs
    for i in range(4):
        y = 0.19 + i * 0.105
        width = 0.185 - (i * 0.017)
        cone(f"Echo_RibL_{i}", (-width, y, 0.15), (-0.06, y + 0.055, 0.203), 0.013, BONE, c, parent=torso, radius_tip=0.009, segments=6)
        cone(f"Echo_RibR_{i}", (width, y, 0.15), (0.06, y + 0.055, 0.203), 0.013, BONE, c, parent=torso, radius_tip=0.009, segments=6)
    # sternum / skin cracks
    cone("Echo_Sternum", (0, 0.12, 0.19), (0, 0.48, 0.195), 0.011, BONE, c, parent=torso, radius_tip=0.006, segments=6)
    # fungal bloom erupting from the back and shoulders
    spines = [
        ((-0.15, 0.44, -0.11), (-0.35, 0.98, -0.37), 0.078),
        ((0.15, 0.47, -0.12), (0.39, 1.13, -0.38), 0.086),
        ((0.00, 0.47, -0.14), (0.03, 1.30, -0.48), 0.083),
        ((-0.27, 0.52, -0.06), (-0.56, 0.86, -0.19), 0.062),
        ((0.27, 0.52, -0.05), (0.56, 0.92, -0.22), 0.065),
        ((-0.06, 0.12, -0.12), (-0.18, 0.42, -0.45), 0.056),
        ((0.08, 0.10, -0.13), (0.22, 0.30, -0.45), 0.052),
        ((0.20, 0.58, -0.12), (0.36, 1.25, -0.12), 0.052),
        ((-0.21, 0.60, -0.12), (-0.43, 1.14, -0.06), 0.05),
    ]
    for i, (bs, tp, r) in enumerate(spines):
        cone(f"Echo_Spine_{i}", bs, tp, r, SPORE_TIS, c, parent=torso, radius_tip=0.012, segments=9)
        if i in (1, 2, 3, 6):
            sphere(f"Echo_SpinePod_{i}", tp, (0.07, 0.095, 0.07), SPORE_GLOW, c, parent=torso, segments=10, rings=6)
    for i in range(5):
        a = -0.45 + i * 0.22
        bs = (math.sin(a) * 0.24, 0.56, -0.02)
        tp = (math.sin(a) * 0.36, 0.86 + (i % 2) * 0.12, -0.10 + math.cos(a) * 0.05)
        cone(f"Echo_ShoulderShoot_{i}", bs, tp, 0.042, SPORE_TIS, c, parent=torso, radius_tip=0.014, segments=7)
        if i in (1, 3):
            sphere(f"Echo_ShoulderPod_{i}", tp, (0.042, 0.065, 0.042), POD_DIM, c, parent=torso, segments=8, rings=5)

    # neck & head
    cone("Echo_Neck", (0, 0.64, 0.02), (0, 0.84, 0.10), 0.075, ECHO_SKIN, c, parent=torso, radius_tip=0.065, segments=12)
    head = new_empty("Head", c, parent=torso, local=(0, 0.72, 0.10))
    sphere("Echo_Skull", (0, 0.16, 0.025), (0.185, 0.225, 0.195), ECHO_SKIN, c, parent=head, segments=22, rings=14)
    # sunken sockets & embers
    for sx in (-1, 1):
        sphere(f"Echo_Socket_{sx}", (sx * 0.07, 0.187, 0.192), (0.07, 0.054, 0.042), MAW, c, parent=head, segments=14, rings=8)
        sphere(f"Echo_Ember_{sx}", (sx * 0.07, 0.185, 0.217), (0.027, 0.02, 0.02), SPORE_GLOW, c, parent=head, segments=10, rings=6)
        sphere(f"Echo_Brow_{sx}", (sx * 0.074, 0.244, 0.165), (0.076, 0.028, 0.065), ECHO_SKIN, c, parent=head, segments=12, rings=7)
        sphere(f"Echo_Cheek_{sx}", (sx * 0.12, 0.112, 0.14), (0.06, 0.065, 0.07), ECHO_SKIN, c, parent=head, segments=12, rings=7)
    sphere("Echo_Nose", (0, 0.142, 0.212), (0.038, 0.055, 0.046), ECHO_SKIN, c, parent=head, segments=12, rings=8)
    sphere("Echo_NostrilL", (-0.016, 0.12, 0.252), (0.012, 0.016, 0.01), MAW, c, parent=head, segments=8, rings=5)
    sphere("Echo_NostrilR", (0.016, 0.12, 0.252), (0.012, 0.016, 0.01), MAW, c, parent=head, segments=8, rings=5)
    # maw cavity behind the jaw
    sphere("Echo_MawBack", (0, 0.068, 0.171), (0.116, 0.075, 0.07), MAW, c, parent=head, segments=16, rings=9)
    # upper teeth
    for i, tx in enumerate((-0.074, -0.039, 0.0, 0.039, 0.074)):
        cone(f"Echo_ToothUpper_{i}", (tx, 0.064, 0.212), (tx * 1.06, -0.008 + abs(tx) * 0.18, 0.222), 0.017, BONE, c,
             parent=head, radius_tip=0.003, segments=6)
    # articulated jaw
    jaw = new_empty("Jaw", c, parent=head, local=(0, 0.083, 0.095))
    sphere("Echo_JawBone", (0, -0.083, 0.065), (0.12, 0.077, 0.102), ECHO_SKIN, c, parent=jaw, segments=16, rings=9)
    sphere("Echo_JawInner", (0, -0.052, 0.11), (0.093, 0.042, 0.058), MAW, c, parent=jaw, segments=14, rings=7)
    for i, tx in enumerate((-0.07, -0.035, 0.0, 0.035, 0.07)):
        cone(f"Echo_ToothLower_{i}", (tx, -0.092, 0.128), (tx * 0.94, -0.02 + abs(tx) * 0.15, 0.145), 0.018, BONE, c,
             parent=jaw, radius_tip=0.003, segments=6)
    # crown of bloom tendrils
    crown = [
        ((0.0, 0.31, -0.03), (0.02, 0.74, -0.24), 0.085),
        ((-0.10, 0.29, -0.03), (-0.26, 0.68, -0.13), 0.065),
        ((0.11, 0.29, -0.03), (0.29, 0.62, -0.11), 0.068),
        ((-0.15, 0.21, -0.09), (-0.39, 0.48, -0.20), 0.06),
        ((0.15, 0.22, -0.09), (0.41, 0.44, -0.18), 0.062),
        ((-0.04, 0.24, -0.12), (-0.12, 0.47, -0.48), 0.05),
        ((0.06, 0.25, -0.12), (0.14, 0.39, -0.49), 0.05),
        ((0.02, 0.32, -0.05), (0.15, 0.60, 0.03), 0.045),
    ]
    for i, (bs, tp, r) in enumerate(crown):
        cone(f"Echo_Crown_{i}", bs, tp, r, SPORE_TIS, c, parent=head, radius_tip=0.013, segments=8)
        if i in (0, 2, 4, 7):
            sphere(f"Echo_CrownPod_{i}", tp, (0.052, 0.067, 0.052), SPORE_GLOW if i in (0, 4) else POD_DIM, c, parent=head, segments=8, rings=5)

    # arms with articulated elbows
    for side, sx in (("L", -1), ("R", 1)):
        arm = new_empty(f"Arm{side}", c, parent=torso, local=(sx * 0.33, 0.53, 0.015))
        sphere(f"Echo_Deltoid{side}", (0, 0, 0), (0.133, 0.14, 0.135), ECHO_SKIN, c, parent=arm, segments=16, rings=9)
        cone(f"Echo_UpperArm{side}", (0, 0, 0), (0, -0.44, 0), 0.09, ECHO_SKIN, c, parent=arm, radius_tip=0.073, segments=12)
        elbow = new_empty(f"Elbow{side}", c, parent=arm, local=(0, -0.44, 0))
        sphere(f"Echo_Elbow{side}", (0, 0, 0), (0.076, 0.084, 0.08), ECHO_SKIN, c, parent=elbow, segments=14, rings=8)
        cone(f"Echo_Forearm{side}", (0, 0, 0), (0, -0.49, 0.015), 0.072, ECHO_SKIN, c, parent=elbow, radius_tip=0.052, segments=12)
        sphere(f"Echo_Palm{side}", (0, -0.525, 0.025), (0.062, 0.098, 0.045), ECHO_SKIN, c, parent=elbow, segments=12, rings=7)
        for fi in range(4):
            fx = (fi - 1.5) * 0.028
            length = 0.22 + (fi in (1, 2)) * 0.07
            cone(f"Echo_Finger{side}_{fi}", (fx, -0.58, 0.033), (fx * 1.22, -0.6 - length, 0.075 + abs(fi - 1.5) * 0.02),
                 0.018, ECHO_SKIN, c, parent=elbow, radius_tip=0.005, segments=6)
        cone(f"Echo_Thumb{side}", (-sx * 0.05, -0.5, 0.045), (-sx * 0.115, -0.66, 0.085), 0.021, ECHO_SKIN, c, parent=elbow, radius_tip=0.006, segments=6)
        # pale spore nodules on the forearm
        for k in range(2):
            sphere(f"Echo_ArmNodule{side}_{k}", (-sx * 0.05, -0.17 - k * 0.16, 0.01), (0.032, 0.055, 0.04), SPORE_TIS, c, parent=elbow, segments=8, rings=5)

    # legs with knees
    for side, sx in (("L", -1), ("R", 1)):
        leg = new_empty(f"Leg{side}", c, parent=hips, local=(sx * 0.135, -0.04, 0))
        sphere(f"Echo_HipJoint{side}", (0, 0, 0), (0.135, 0.14, 0.14), CLOTH_DARK, c, parent=leg, segments=14, rings=8)
        cone(f"Echo_Thigh{side}", (0, 0, 0), (0, -0.46, 0.018), 0.115, CLOTH_DARK, c, parent=leg, radius_tip=0.085, segments=12)
        knee = new_empty(f"Knee{side}", c, parent=leg, local=(0, -0.46, 0.018))
        sphere(f"Echo_Knee{side}", (0, 0, 0), (0.09, 0.10, 0.095), ECHO_SKIN, c, parent=knee, segments=14, rings=8)
        cone(f"Echo_Shin{side}", (0, 0, 0), (0, -0.46, -0.008), 0.08, CLOTH_DARK, c, parent=knee, radius_tip=0.052, segments=12)
        box(f"Echo_Foot{side}", (0, -0.49, 0.065), (0.115, 0.09, 0.285), RUBBER, c, parent=knee, bevel=0.035)
        for k in range(2):
            sphere(f"Echo_ShinPod{side}_{k}", (sx * 0.065, -0.15 - k * 0.15, 0.015), (0.028, 0.05, 0.04), SPORE_TIS, c, parent=knee, segments=8, rings=5)
    return root


# ===========================================================================
# XIAOMAN — Su Xiaoman, 11 years old
# ===========================================================================
def build_xiaoman():
    c = C_XM
    root = new_empty("Xiaoman", c)
    hips = new_empty("XiaomanHips", c, parent=root, local=(0, 0.635, 0.035))
    sphere("Xiaoman_Pelvis", (0, 0, 0), (0.155, 0.13, 0.125), CLOTH_DARK, c, parent=hips, segments=16, rings=9)
    torso = new_empty("XiaomanTorso", c, parent=hips, local=(0, 0.02, 0))
    # yellow raincoat body + flared hem
    sphere("Xiaoman_CoatChest", (0, 0.225, 0), (0.195, 0.27, 0.15), CLOTH_YELLOW, c, parent=torso, segments=20, rings=12)
    cone("Xiaoman_CoatHem", (0, 0.10, 0), (0, -0.175, 0), 0.178, CLOTH_YELLOW, c, parent=torso, radius_tip=0.255, segments=18)
    sphere("Xiaoman_HoodBack", (0, 0.40, -0.105), (0.205, 0.165, 0.145), CLOTH_YELLOW, c, parent=torso, segments=18, rings=10)
    sphere("Xiaoman_Collar", (0, 0.432, 0.0), (0.195, 0.072, 0.145), CLOTH_YELLOW, c, parent=torso, segments=18, rings=9)
    # reflective strip across the chest and back
    sphere("Xiaoman_ReflectiveFront", (0, 0.222, 0.143), (0.112, 0.022, 0.018), SILVER, c, parent=torso, segments=14, rings=6)
    # coat placket / buttons
    box("Xiaoman_Placket", (0, 0.22, 0.146), (0.022, 0.34, 0.016), solid("ChCoatSeam", "#8d6926", 0.82), c, parent=torso)
    for i in range(3):
        sphere(f"Xiaoman_Button_{i}", (0.0, 0.34 - i * 0.115, 0.158), (0.018, 0.018, 0.012), DARK_METAL, c, parent=torso, segments=10, rings=6)
    # little pockets
    for sx in (-1, 1):
        box(f"Xiaoman_Pocket_{sx}", (sx * 0.115, 0.07, 0.153), (0.085, 0.075, 0.018), CLOTH_YELLOW, c, parent=torso, bevel=0.014)
    # neck
    cone("Xiaoman_Neck", (0, 0.44, 0.01), (0, 0.51, 0.015), 0.052, SKIN_WARM, c, parent=torso, radius_tip=0.05, segments=12)
    # head
    head = new_empty("XiaomanHead", c, parent=torso, local=(0, 0.455, 0.012))
    sphere("Xiaoman_Face", (0, 0.158, 0.025), (0.142, 0.17, 0.136), SKIN_WARM, c, parent=head, segments=24, rings=16)
    sphere("Xiaoman_HairBack", (0, 0.19, -0.02), (0.164, 0.188, 0.153), HAIR, c, parent=head, segments=24, rings=14)
    # fringe / bangs
    for i, bx in enumerate((-0.092, -0.035, 0.032, 0.09)):
        sphere(f"Xiaoman_Bang_{i}", (bx, 0.272 - abs(bx) * 0.12, 0.093), (0.044, 0.06, 0.048), HAIR, c, parent=head, segments=14, rings=8)
    for sx in (-1, 1):
        sphere(f"Xiaoman_SideHair_{sx}", (sx * 0.138, 0.135, 0.0), (0.052, 0.142, 0.092), HAIR, c, parent=head, segments=14, rings=8)
    sphere("Xiaoman_HairTuft", (0.04, 0.342, -0.01), (0.07, 0.048, 0.07), HAIR_HI, c, parent=head, segments=12, rings=6)
    # eyes — large dark shapes, tiny catchlights
    for sx in (-1, 1):
        sphere(f"Xiaoman_Eye_{sx}", (sx * 0.056, 0.158, 0.152), (0.03, 0.039, 0.017), EYE_DARK, c, parent=head, segments=16, rings=10)
        sphere(f"Xiaoman_Catchlight_{sx}", (sx * 0.049, 0.173, 0.166), (0.0085, 0.009, 0.006), EYE_WHITE, c, parent=head, segments=8, rings=5)
        sphere(f"Xiaoman_EyeShine_{sx}", (sx * 0.063, 0.148, 0.164), (0.004, 0.004, 0.003), EYE_WHITE, c, parent=head, segments=6, rings=4)
        sphere(f"Xiaoman_Brow_{sx}", (sx * 0.058, 0.207, 0.143), (0.036, 0.008, 0.012), HAIR, c, parent=head, segments=10, rings=5)
        sphere(f"Xiaoman_Blush_{sx}", (sx * 0.088, 0.105, 0.12), (0.034, 0.018, 0.012), BLUSH, c, parent=head, segments=10, rings=5)
    sphere("Xiaoman_Nose", (0, 0.118, 0.155), (0.015, 0.02, 0.017), solid("ChNoseWarm", "#b98870", 0.7), c, parent=head, segments=10, rings=6)
    sphere("Xiaoman_Mouth", (0, 0.077, 0.142), (0.026, 0.009, 0.012), LIP, c, parent=head, segments=12, rings=5)
    # little red hair clip
    box("Xiaoman_HairClip", (0.122, 0.265, 0.065), (0.046, 0.018, 0.022), RED_STRING, c, parent=head, bevel=0.006)

    # arms
    for side, sx in (("L", -1), ("R", 1)):
        arm = new_empty(f"XiaomanArm{side}", c, parent=torso, local=(sx * 0.195, 0.365, 0.005))
        sphere(f"Xiaoman_Shoulder{side}", (0, 0, 0), (0.09, 0.098, 0.09), CLOTH_YELLOW, c, parent=arm, segments=16, rings=9)
        cone(f"Xiaoman_UpperArm{side}", (0, 0, 0), (0, -0.195, 0), 0.075, CLOTH_YELLOW, c, parent=arm, radius_tip=0.066, segments=12)
        sphere(f"Xiaoman_ArmStrip{side}", (0, -0.12, 0), (0.074, 0.016, 0.071), SILVER, c, parent=arm, segments=14, rings=6)
        elbow = new_empty(f"XiaomanElbow{side}", c, parent=arm, local=(0, -0.195, 0))
        sphere(f"Xiaoman_Elbow{side}", (0, 0, 0), (0.066, 0.072, 0.066), CLOTH_YELLOW, c, parent=elbow, segments=14, rings=8)
        cone(f"Xiaoman_Forearm{side}", (0, 0, 0), (0, -0.185, 0.012), 0.063, CLOTH_YELLOW, c, parent=elbow, radius_tip=0.052, segments=12)
        # bandaged right forearm + scratch
        if side == "R":
            sphere("Xiaoman_Bandage", (0, -0.105, 0.014), (0.06, 0.072, 0.06), BANDAGE, c, parent=elbow, segments=14, rings=8)
            sphere("Xiaoman_Wound", (sx * 0.045, -0.09, 0.048), (0.027, 0.04, 0.016), WOUND, c, parent=elbow, segments=10, rings=6)
        sphere(f"Xiaoman_Hand{side}", (0, -0.222, 0.02), (0.052, 0.068, 0.04), SKIN_WARM, c, parent=elbow, segments=14, rings=8)
        for fi in range(3):
            cone(f"Xiaoman_Finger{side}_{fi}", ((fi - 1) * 0.026, -0.26, 0.02), ((fi - 1) * 0.03, -0.305, 0.035), 0.015,
                 SKIN_WARM, c, parent=elbow, radius_tip=0.008, segments=6)
        cone(f"Xiaoman_Thumb{side}", (-sx * 0.035, -0.222, 0.035), (-sx * 0.065, -0.26, 0.058), 0.016, SKIN_WARM, c, parent=elbow, radius_tip=0.009, segments=6)

    # backpack + plush bunny
    pack = new_empty("XiaomanBackpack", c, parent=torso, local=(0, 0.245, -0.145))
    sphere("Xiaoman_PackBody", (0, 0, -0.055), (0.158, 0.205, 0.105), TEAL, c, parent=pack, segments=18, rings=10)
    sphere("Xiaoman_PackPocket", (0, -0.06, -0.135), (0.112, 0.095, 0.052), TEAL_DARK, c, parent=pack, segments=14, rings=8)
    box("Xiaoman_PackZipper", (0, -0.025, -0.178), (0.14, 0.012, 0.012), SILVER, c, parent=pack)
    box("Xiaoman_PackHandle", (0, 0.198, -0.05), (0.085, 0.04, 0.03), TEAL_DARK, c, parent=pack, bevel=0.012)
    # straps hugging shoulders
    for sx in (-1, 1):
        box(f"Xiaoman_PackStrap_{sx}", (sx * 0.115, 0.21, 0.133), (0.043, 0.34, 0.022), TEAL_DARK, c, parent=torso, bevel=0.012)
        box(f"Xiaoman_PackStrapTop_{sx}", (sx * 0.115, 0.405, 0.07), (0.043, 0.024, 0.18), TEAL_DARK, c, parent=torso, bevel=0.008)
    # patch
    box("Xiaoman_PackPatch", (0.06, 0.04, -0.033), (0.07, 0.07, 0.018), BANDAGE, c, parent=pack, bevel=0.015)
    # bunny plush hanging from side of pack
    bunny = new_empty("Xiaoman_Bunny", c, parent=pack, local=(0.17, -0.03, -0.125))
    sphere("Xiaoman_BunnyBody", (0.005, -0.055, 0), (0.055, 0.085, 0.05), BUNNY, c, parent=bunny, segments=14, rings=8)
    sphere("Xiaoman_BunnyHead", (0.01, 0.035, 0.005), (0.05, 0.052, 0.048), BUNNY, c, parent=bunny, segments=14, rings=8)
    for ex in (-0.025, 0.035):
        cone(f"Xiaoman_BunnyEar_{ex}", (ex, 0.07, 0), (ex * 1.25 + 0.008, 0.185, -0.005), 0.022, BUNNY, c, parent=bunny, radius_tip=0.015, segments=8)
        cone(f"Xiaoman_BunnyEarInner_{ex}", (ex, 0.085, 0.015), (ex * 1.25 + 0.008, 0.168, 0.011), 0.011, BUNNY_PINK, c, parent=bunny, radius_tip=0.006, segments=6)
    sphere("Xiaoman_BunnyEyeA", (-0.009, 0.048, 0.048), (0.009, 0.011, 0.006), EYE_DARK, c, parent=bunny, segments=8, rings=5)
    sphere("Xiaoman_BunnyEyeB", (0.029, 0.048, 0.048), (0.009, 0.011, 0.006), EYE_DARK, c, parent=bunny, segments=8, rings=5)
    sphere("Xiaoman_BunnyNose", (0.01, 0.031, 0.052), (0.007, 0.005, 0.004), BUNNY_PINK, c, parent=bunny, segments=8, rings=5)
    for ax, az in ((-0.045, 0.01), (0.065, 0.01), (-0.04, -0.075), (0.055, -0.075)):
        sphere(f"Xiaoman_BunnyPaw_{ax}", (ax, -0.06 if ax == 0.0 else (0.0 if az > 0 else -0.11), az), (0.025, 0.038, 0.026), BUNNY, c, parent=bunny, segments=10, rings=6)

    # legs and boots
    for side, sx in (("L", -1), ("R", 1)):
        leg = new_empty(f"XiaomanLeg{side}", c, parent=hips, local=(sx * 0.082, -0.035, 0))
        cone(f"Xiaoman_Thigh{side}", (0, 0, 0), (0, -0.21, 0.005), 0.066, CLOTH_DARK, c, parent=leg, radius_tip=0.054, segments=12)
        knee = new_empty(f"XiaomanKnee{side}", c, parent=leg, local=(0, -0.21, 0.005))
        cone(f"Xiaoman_Shin{side}", (0, 0, 0), (0, -0.20, 0.0), 0.052, CLOTH_DARK, c, parent=knee, radius_tip=0.045, segments=12)
        sphere(f"Xiaoman_BootTop{side}", (0, -0.16, 0.015), (0.064, 0.06, 0.062), BOOT, c, parent=knee, segments=12, rings=7)
        box(f"Xiaoman_Boot{side}", (0, -0.225, 0.055), (0.108, 0.095, 0.205), BOOT, c, parent=knee, bevel=0.035)
        box(f"Xiaoman_BootSole{side}", (0, -0.272, 0.058), (0.115, 0.025, 0.215), solid("ChSole", "#b6aa82", 0.8), c, parent=knee, bevel=0.01)
    return root


# ===========================================================================
# LIN QI — protagonist (key art / cinematic character, 28, former signal engineer)
# ===========================================================================
def build_linqi():
    c = C_LQ
    root = new_empty("LinQi", c)
    hips = new_empty("LinQiHips", c, parent=root, local=(0, 0.90, 0))
    sphere("LinQi_Pelvis", (0, 0, 0), (0.195, 0.16, 0.155), CLOTH_DARK, c, parent=hips, segments=20, rings=11)
    # belt and pouches
    cone("LinQi_Belt", (0, 0.075, 0), (0, 0.015, 0), 0.202, BOOT, c, parent=hips, segments=20, radius_tip=0.202)
    box("LinQi_Buckle", (0, 0.04, 0.19), (0.065, 0.045, 0.03), STEEL, c, parent=hips, bevel=0.01)
    box("LinQi_Pouch", (-0.19, 0.0, 0.06), (0.075, 0.13, 0.1), BOOT, c, parent=hips, bevel=0.025)
    box("LinQi_PouchFlap", (-0.19, 0.055, 0.115), (0.08, 0.04, 0.035), TEAL_DARK, c, parent=hips, bevel=0.01)

    torso = new_empty("LinQiTorso", c, parent=hips, local=(0, 0.0, 0))
    sphere("LinQi_Jacket", (0, 0.30, 0.015), (0.225, 0.355, 0.158), CLOTH_ORANGE, c, parent=torso, segments=22, rings=14)
    sphere("LinQi_Waist", (0, 0.03, 0.01), (0.19, 0.17, 0.15), CLOTH_ORANGE, c, parent=torso, segments=20, rings=11)
    sphere("LinQi_ShoulderL", (-0.235, 0.49, 0.005), (0.105, 0.105, 0.12), CLOTH_ORANGE, c, parent=torso, segments=16, rings=9)
    sphere("LinQi_ShoulderR", (0.235, 0.49, 0.005), (0.105, 0.105, 0.12), CLOTH_ORANGE, c, parent=torso, segments=16, rings=9)
    # collar & hood bunched behind the neck
    sphere("LinQi_Collar", (0, 0.59, 0.0), (0.155, 0.085, 0.14), CLOTH_ORANGE, c, parent=torso, segments=18, rings=10)
    sphere("LinQi_Hood", (0, 0.565, -0.115), (0.19, 0.12, 0.125), CLOTH_ORANGE, c, parent=torso, segments=18, rings=10)
    # reflective bands
    box("LinQi_ChestBand", (0, 0.33, 0.161), (0.37, 0.044, 0.025), SILVER, c, parent=torso, bevel=0.01)
    box("LinQi_ChestBandThin", (0, 0.275, 0.159), (0.35, 0.012, 0.022), SILVER, c, parent=torso)
    box("LinQi_Zipper", (0, 0.29, 0.176), (0.02, 0.47, 0.02), DARK_METAL, c, parent=torso)
    box("LinQi_ChestBadge", (-0.11, 0.41, 0.16), (0.085, 0.042, 0.022), TEAL_DARK, c, parent=torso, bevel=0.008)
    box("LinQi_ChestBadgeLine", (-0.11, 0.41, 0.174), (0.058, 0.01, 0.012), SILVER, c, parent=torso)
    # backpack
    pack = new_empty("LinQiBackpack", c, parent=torso, local=(0, 0.31, -0.155))
    sphere("LinQi_PackBody", (0, 0.04, -0.115), (0.225, 0.33, 0.15), TEAL_DARK, c, parent=pack, segments=22, rings=12)
    sphere("LinQi_PackPocket", (0, -0.06, -0.245), (0.165, 0.145, 0.06), TEAL, c, parent=pack, segments=18, rings=9)
    # rolled blanket on top of the pack (axis x)
    cone("LinQi_Blanket", (-0.24, 0.37, -0.12), (0.24, 0.37, -0.12), 0.078, CLOTH_YELLOW, c, parent=pack, segments=18)
    for bx in (-0.15, 0.15):
        cone(f"LinQi_BlanketStrap_{bx}", (bx, 0.37, -0.12), (bx + 0.028, 0.37, -0.12), 0.084, BOOT, c, parent=pack, segments=18)
    # dangling carabiner + small torch on the side of pack
    cone("LinQi_PackTorch", (0.2, 0.06, -0.16), (0.2, -0.13, -0.16), 0.036, STEEL, c, parent=pack, segments=10)
    sphere("LinQi_PackKeyring", (0.19, 0.16, -0.17), (0.035, 0.05, 0.025), SILVER, c, parent=pack, segments=10, rings=6)
    for sx in (-1, 1):
        box(f"LinQi_PackStrap_{sx}", (sx * 0.145, 0.30, 0.155), (0.05, 0.38, 0.025), TEAL_DARK, c, parent=torso, bevel=0.012)
        box(f"LinQi_PackStrapTop_{sx}", (sx * 0.145, 0.535, 0.08), (0.052, 0.03, 0.18), TEAL_DARK, c, parent=torso, bevel=0.008)

    neck = cone("LinQi_Neck", (0, 0.59, 0.01), (0, 0.68, 0.025), 0.06, SKIN_WARM, c, parent=torso, radius_tip=0.055, segments=14)
    head = new_empty("LinQiHead", c, parent=torso, local=(0, 0.625, 0.025))
    sphere("LinQi_Face", (0, 0.155, 0.03), (0.134, 0.174, 0.133), SKIN_WARM, c, parent=head, segments=24, rings=16)
    sphere("LinQi_HairBack", (0, 0.185, -0.012), (0.154, 0.185, 0.146), HAIR, c, parent=head, segments=24, rings=14)
    # asymmetric fringe swept across
    for i, (bx, by, bz, sw, sh, sd) in enumerate([(-0.085, 0.265, 0.085, 0.055, 0.065, 0.05), (-0.025, 0.272, 0.105, 0.058, 0.07, 0.048),
                                                 (0.042, 0.268, 0.102, 0.056, 0.065, 0.048), (0.098, 0.25, 0.075, 0.04, 0.075, 0.05)]):
        sphere(f"LinQi_Fringe_{i}", (bx, by, bz), (sw, sh, sd), HAIR, c, parent=head, segments=14, rings=8)
    for sx in (-1, 1):
        sphere(f"LinQi_SideHair_{sx}", (sx * 0.129, 0.12, 0.005), (0.045, 0.14, 0.084), HAIR, c, parent=head, segments=14, rings=8)
    # low ponytail
    sphere("LinQi_PonyTie", (0, 0.105, -0.135), (0.055, 0.045, 0.05), RED_STRING, c, parent=head, segments=12, rings=7)
    cone("LinQi_PonytailA", (0, 0.10, -0.15), (0.015, -0.03, -0.235), 0.068, HAIR, c, parent=head, radius_tip=0.058, segments=12)
    cone("LinQi_PonytailB", (0.015, -0.03, -0.235), (0.01, -0.205, -0.24), 0.058, HAIR, c, parent=head, radius_tip=0.016, segments=12)
    # face
    for sx in (-1, 1):
        sphere(f"LinQi_Eye_{sx}", (sx * 0.052, 0.158, 0.151), (0.027, 0.027, 0.015), EYE_DARK, c, parent=head, segments=16, rings=9)
        sphere(f"LinQi_EyeShine_{sx}", (sx * 0.046, 0.17, 0.164), (0.007, 0.008, 0.005), EYE_WHITE, c, parent=head, segments=8, rings=5)
        sphere(f"LinQi_Brow_{sx}", (sx * 0.055, 0.203, 0.139), (0.036, 0.008, 0.013), HAIR, c, parent=head, segments=10, rings=5)
        sphere(f"LinQi_Cheek_{sx}", (sx * 0.082, 0.11, 0.122), (0.031, 0.016, 0.012), BLUSH, c, parent=head, segments=10, rings=5)
    sphere("LinQi_Nose", (0, 0.118, 0.16), (0.015, 0.029, 0.021), SKIN_WARM, c, parent=head, segments=12, rings=7)
    sphere("LinQi_Mouth", (0, 0.075, 0.147), (0.029, 0.01, 0.012), LIP, c, parent=head, segments=12, rings=5)
    # little scar on left brow
    box("LinQi_BrowScar", (-0.075, 0.182, 0.158), (0.009, 0.034, 0.008), WOUND, c, parent=head, bevel=0.002)

    # arms
    for side, sx in (("L", -1), ("R", 1)):
        arm = new_empty(f"LinQiArm{side}", c, parent=torso, local=(sx * 0.255, 0.475, 0.005))
        sphere(f"LinQi_ShoulderMesh{side}", (0, 0, 0), (0.095, 0.105, 0.105), CLOTH_ORANGE, c, parent=arm, segments=16, rings=9)
        cone(f"LinQi_UpperArm{side}", (0, 0, 0), (0, -0.335, 0), 0.085, CLOTH_ORANGE, c, parent=arm, radius_tip=0.07, segments=14)
        sphere(f"LinQi_ArmBand{side}", (0, -0.245, 0), (0.075, 0.035, 0.078), SILVER, c, parent=arm, segments=16, rings=7)
        elbow = new_empty(f"LinQiElbow{side}", c, parent=arm, local=(0, -0.335, 0))
        sphere(f"LinQi_Elbow{side}", (0, 0, 0), (0.07, 0.072, 0.072), CLOTH_ORANGE, c, parent=elbow, segments=14, rings=8)
        cone(f"LinQi_Forearm{side}", (0, 0, 0), (0, -0.30, 0.02), 0.066, CLOTH_ORANGE, c, parent=elbow, radius_tip=0.052, segments=14)
        sphere(f"LinQi_Cuff{side}", (0, -0.285, 0.02), (0.061, 0.03, 0.063), DARK_METAL, c, parent=elbow, segments=14, rings=7)
        # red string bracelet on right wrist, inherited from her sister
        if side == "R":
            sphere("LinQi_RedString", (0, -0.267, 0.018), (0.061, 0.016, 0.063), RED_STRING, c, parent=elbow, segments=16, rings=6)
            sphere("LinQi_RedStringKnot", (0, -0.267, 0.078), (0.016, 0.018, 0.014), RED_STRING, c, parent=elbow, segments=8, rings=5)
        sphere(f"LinQi_Hand{side}", (0, -0.355, 0.035), (0.052, 0.075, 0.042), SKIN_WARM, c, parent=elbow, segments=14, rings=8)
        for fi in range(3):
            cone(f"LinQi_Finger{side}_{fi}", ((fi - 1) * 0.027, -0.40, 0.035), ((fi - 1) * 0.035, -0.47, 0.055), 0.016, SKIN_WARM, c, parent=elbow, radius_tip=0.009, segments=6)
        cone(f"LinQi_Thumb{side}", (-sx * 0.035, -0.355, 0.05), (-sx * 0.075, -0.41, 0.075), 0.018, SKIN_WARM, c, parent=elbow, radius_tip=0.01, segments=6)
    # flashlight gripped in right hand (local to ElbowR)
    elb = bpy.data.objects["LinQiElbowR"]
    cone("LinQi_Flashlight", (0, -0.395, -0.045), (0, -0.395, 0.23), 0.035, DARK_METAL, c, parent=elb, segments=14)
    cone("LinQi_FlashlightHead", (0, -0.395, 0.18), (0, -0.395, 0.265), 0.048, STEEL, c, parent=elb, radius_tip=0.06, segments=14)
    cone("LinQi_FlashlightLens", (0, -0.395, 0.264), (0, -0.395, 0.272), 0.052, LENS, c, parent=elb, segments=16)
    cone("LinQi_FlashlightGrip", (0, -0.395, -0.025), (0, -0.395, 0.07), 0.039, RUBBER, c, parent=elb, segments=14)

    # legs
    for side, sx in (("L", -1), ("R", 1)):
        leg = new_empty(f"LinQiLeg{side}", c, parent=hips, local=(sx * 0.105, -0.025, 0))
        cone(f"LinQi_Thigh{side}", (0, 0, 0), (0, -0.43, 0.012), 0.102, CLOTH_DARK, c, parent=leg, radius_tip=0.082, segments=14)
        # cargo pocket
        box(f"LinQi_ThighPocket{side}", (sx * 0.07, -0.24, 0.045), (0.065, 0.14, 0.125), TEAL_DARK, c, parent=leg, bevel=0.02)
        knee = new_empty(f"LinQiKnee{side}", c, parent=leg, local=(0, -0.43, 0.012))
        sphere(f"LinQi_Knee{side}", (0, 0, 0), (0.083, 0.085, 0.09), CLOTH_DARK, c, parent=knee, segments=16, rings=9)
        cone(f"LinQi_Shin{side}", (0, 0, 0), (0, -0.405, -0.005), 0.079, CLOTH_DARK, c, parent=knee, radius_tip=0.058, segments=14)
        sphere(f"LinQi_BootCuff{side}", (0, -0.335, 0.008), (0.068, 0.062, 0.072), BOOT, c, parent=knee, segments=14, rings=8)
        box(f"LinQi_Boot{side}", (0, -0.422, 0.075), (0.125, 0.11, 0.285), BOOT, c, parent=knee, bevel=0.045)
        box(f"LinQi_BootSole{side}", (0, -0.478, 0.078), (0.132, 0.03, 0.295), solid("ChBootSole", "#111415", 0.75), c, parent=knee, bevel=0.012)
    return root


# ===========================================================================
# FIRST-PERSON HANDS
# ===========================================================================
def build_fp_hands():
    c = C_FP
    root = new_empty("FPHands", c)
    # arm: elbow near bottom-right of screen, wrist forward-left
    elbow = Vector((0.54, -0.54, -0.20))
    wrist = Vector((0.235, -0.245, -0.58))
    arm_dir = (wrist - elbow).normalized()
    cone("FP_Sleeve", elbow, wrist, 0.092, CLOTH_ORANGE, c, parent=root, radius_tip=0.060, segments=18)
    cuff_a = wrist - arm_dir * 0.09
    cuff_b = wrist + arm_dir * 0.015
    cone("FP_Cuff", cuff_a, cuff_b, 0.066, DARK_METAL, c, parent=root, segments=18)
    band_a = wrist - arm_dir * 0.17
    band_b = wrist - arm_dir * 0.115
    cone("FP_ReflectiveBand", band_a, band_b, 0.071, SILVER, c, parent=root, segments=18)
    # hand around the flashlight grip
    hand_c = Vector((0.216, -0.222, -0.625))
    sphere("FP_HandBack", hand_c, (0.067, 0.055, 0.085), SKIN_WARM, c, parent=root, segments=20, rings=11)
    # knuckle mound
    sphere("FP_Knuckles", hand_c + Vector((0.036, 0.012, -0.012)), (0.042, 0.043, 0.075), SKIN_WARM, c, parent=root, segments=16, rings=9)
    # flashlight along forward axis
    torch_a = Vector((0.235, -0.25, -0.47))
    torch_b = Vector((0.185, -0.145, -0.86))
    torch_dir = (torch_b - torch_a).normalized()
    torch_len = (torch_b - torch_a).length
    # split torch into body, knurled grip, flared head, lens
    cone("FP_TorchBody", torch_a + torch_dir * 0.07, torch_a + torch_dir * 0.285, 0.035, DARK_METAL, c, parent=root, segments=18)
    cone("FP_TorchGrip", torch_a + torch_dir * 0.07, torch_a + torch_dir * 0.175, 0.038, RUBBER, c, parent=root, segments=18)
    cone("FP_TorchHead", torch_a + torch_dir * 0.27, torch_a + torch_dir * 0.365, 0.039, STEEL, c, parent=root, radius_tip=0.056, segments=18)
    cone("FP_TorchRing", torch_a + torch_dir * 0.352, torch_a + torch_dir * 0.372, 0.058, DARK_METAL, c, parent=root, segments=18)
    cone("FP_TorchLens", torch_a + torch_dir * 0.369, torch_a + torch_dir * 0.376, 0.050, LENS, c, parent=root, segments=20)
    # side switch
    sphere("FP_TorchSwitch", torch_a + torch_dir * 0.185 + Vector((0.035, 0.005, 0.0)), (0.013, 0.022, 0.03), CLOTH_ORANGE, c, parent=root, segments=10, rings=6)
    # fingers wrapped around grip; four curved digit segments
    for fi in range(4):
        f = fi / 3.0
        base = torch_a + torch_dir * (0.13 + f * 0.10) + Vector((0.018, 0.008, 0.0))
        c1 = base + Vector((0.048, 0.038, 0.0))
        c2 = base + Vector((0.005, 0.07, 0.006))
        cone(f"FP_FingerA_{fi}", base, c1, 0.018, SKIN_WARM, c, parent=root, radius_tip=0.017, segments=10)
        sphere(f"FP_FingerKnuckle_{fi}", c1, (0.019, 0.019, 0.02), SKIN_WARM, c, parent=root, segments=10, rings=6)
        cone(f"FP_FingerB_{fi}", c1, c2, 0.017, SKIN_WARM, c, parent=root, radius_tip=0.014, segments=10)
    # thumb resting over the top of the torch
    tb = torch_a + torch_dir * 0.16 + Vector((-0.03, -0.015, 0.0))
    cone("FP_ThumbA", tb, tb + Vector((0.02, 0.055, -0.045)), 0.022, SKIN_WARM, c, parent=root, radius_tip=0.018, segments=10)
    cone("FP_ThumbB", tb + Vector((0.02, 0.055, -0.045)), tb + Vector((0.052, 0.068, -0.085)), 0.018, SKIN_WARM, c, parent=root, radius_tip=0.014, segments=10)
    # wrist & red string, short
    wb = wrist + arm_dir * 0.02
    cone("FP_Wrist", wb, hand_c + Vector((-0.025, 0.01, 0.05)), 0.048, SKIN_WARM, c, parent=root, segments=16)
    sphere("FP_RedString", wb + arm_dir * 0.03, (0.054, 0.054, 0.026), RED_STRING, c, parent=root, segments=18, rings=7)
    return root


# Build & export -------------------------------------------------------------
build_echo()
build_xiaoman()
build_linqi()
build_fp_hands()

export_glb(C_ECHO, MODELS / "echo.glb")
export_glb(C_XM, MODELS / "xiaoman.glb")
export_glb(C_LQ, MODELS / "linqi.glb")
export_glb(C_FP, MODELS / "fp_hands.glb")
save_blend("AshenLastExit_characters.blend")
print("CHARACTERS_BUILD_OK")
