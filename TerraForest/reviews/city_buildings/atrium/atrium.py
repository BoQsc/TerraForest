# SPDX-License-Identifier: 0BSD
"""Concept B, offline model authoring. Run with Python -B to update atrium.tscn."""
from math import sin, cos, pi
from random import Random

from kit import at, part, box, steel, rod, lamp, tube, export

rng = Random(501)
pick = rng.choice
drift = rng.uniform
ink, frame, trim, silver = "303034", "4f5356", "85847f", "e1dbd0"
paper, white, wood = "fffffc", "ede9e2", "d4af7d"
high_detail = False
joinery = False


def skin(x, y, z, w, h, depth=.09, *, pins=False, tint="e8e4de"):
    part("fibre", tint, x, y, z-depth/2, w-.009, h-.009, depth)
    if pins:
        for i in (-1, 1):
            for j in (-1, 1):
                tube("78736b", x+i*(w/2-.075), y+j*(h/2-.085), z+.001,
                     .018, .003, tilt=pi/2)


def fold(x, y, z, w, h):
    for i in range(w*2):
        u = x+i*.5+.25
        part("blue", "ffffff", u, y+h/2, z, .496, h, .11)
        part("blue", "e1edee", u-.24, y+h/2, z+.063, .023, h, .032)


def blind(x, top, z, w, n):
    for j in range(n):
        steel("c8c8bc", x, top-j*.043, z, w, .006, .047, tilt=.63, shape="flat")
    for dx in (-.34, .34):
        box("918572", x+dx*w, top-n*.0215, z, .006, n*.043, .006, shape="flat")
    box(trim, x, top-n*.043, z, w, .019, .044)


def glazing(x, y, z, width, heights, opening=False, blinds=(), privacy=False):
    """Integer metre bays. Share one mullion at each joint."""
    finish = "front" if high_detail and z >= -.001 and x != 0 and not privacy else "glass"
    h = sum(heights)
    for i in range(width):
        level = y
        for row, span in enumerate(heights):
            if not (opening and row == 0 and i in (width//2-1, width//2)):
                part(finish, "2e3936", x+i+.5, level+span/2, z, .978, span-.032, .012, shape="flat")
                if not row and blinds:
                    blind(x+i+.5, level+span-.062, z-.112, .96, blinds[i % len(blinds)])
                if not row and privacy:
                    part("frost", "cecbc2", x+i+.5, y+1.395, z+.009, .966, .19, .004, shape="flat")
            level += span
    for i in range(width+1):
        gap = 2 if opening and i == width//2 else 0
        steel(frame, x+i, y+(h+gap)/2, z, .055, h-gap, .117)
        steel(ink, x+i, y+(h+gap)/2, z+.06, .038, h-gap, .013)
    level = y
    for j, span in enumerate([0]+list(heights)):
        level += span
        if not (opening and not j):
            steel(frame, x+width/2, level, z, width, .057, .108)
            steel(ink, x+width/2, level-.017, z+.058, width, .012, .012)


def door(sign):
    x = sign*.5
    for u in (-.459, .459):
        steel(frame, x+u, 1, .008, .067, 1.99, .117)
        steel(ink, x+u, 1, .071, .044, 1.99, .016)
    for y in (.075, 1.936):
        steel(frame, x, y, .008, .88, .114, .109)
    part("front" if high_detail else "glass", "546971", x, 1, .02, .87, 1.8, .014, shape="flat")
    for side in (-1, 1):
        tube(silver, sign*.099, .94, side*.144, .033, 1.26)
        for y in (.42, 1.46):
            tube(silver, sign*.099, y, side*.089, .023, .11, tilt=pi/2)
    for y in (.28, 1.73):
        tube(trim, sign*.976, y, .081, .023, .118)


def strip(x, y, z, length, drop=0, turn=0):
    with at(x, y, z, turn):
        steel(trim, 0, -.025, 0, length, .05, .13)
        part("light", "ffda9d", 0, -.059, 0, length-.041, .023, .106)
        if drop:
            for a in (-1, 1):
                tube(trim, a*length*.38, drop/2, 0, .009, drop)


def fascia(x, z, front, side):
    # 125 mm bottom-seated deck. Corner returns stop inside the front lip.
    steel("76736e", x, 6.0625, z, .995, .125, .995)
    if front:
        steel(frame, x, 6.1875, z+.4375, 1, .125, .125)
    if side:
        length = .875 if front else 1
        steel(frame, x+side*.4375, 6.1875, z-(1-length)/2, .125, .125, length)


def canopy():
    cells = {}
    for i in range(-3, 3):
        for j in range(3):
            side = -1 if i == -3 else int(i == 2)
            cells[i, 6, j] = "corner" if side and j == 2 else ("fascia" if side or j == 2 else "deck")
            fascia(i+.5, j+.5, j == 2, side)
    for sign in (-1, 1):
        x = sign*2.5
        for i in range(6):
            cells[int(x-.5), i, 2] = "post"
            tube("888687", x, i+.5, 2.5, .25, 1)
        for y in (.036, 5.964):
            tube(frame, x, y, 2.5, .28, .072)
            tube("b4aca0", x, y, 2.5, .282, .014)
        tube(ink, sign, 5.991, 1.5, .235, .024)
        tube(silver, sign, 5.979, 1.5, .211, .015)
        tube("ffda98", sign, 5.971, 1.5, .174, .022, "light")
        lamp(sign, 5.79, 1.5, .88, 2.45)
    assert [list(cells.values()).count(n) for n in ("corner", "fascia", "deck", "post")] == [2, 8, 8, 12]
    for y, h, col, d in ((6.11,.195,frame,.025), (6.218,.023,ink,.05), (6.24,.02,trim,.069),
                         (6.027,.023,trim,.047)):
        steel(col, 0, y, 3.012, 6.04, h, d)
        for a in (-1, 1):
            steel(col, a*3.012, y, 1.5, d, h, 3.015)


def screen(x, y, z):
    for i in range(5):
        steel(frame, x+.1+i*.2, y+.5, z+.174, .05, .999, .25)
        steel("898782", x+.1+i*.2, y+.5, z+.3, .044, .998, .009)
    for h in (.18, .82):
        steel(ink, x+.5, y+h, z+.025, .99, .045, .05)


def portal():
    canopy()
    glazing(-3, 0, 0, 6, [2, 1, 2, 1], True)
    for sign in (-1, 1):
        door(sign)
        with at(sign*3, 0, 0, pi/2):
            glazing(0, 0, 0, 4, [2, 1, 2, 1])
        planter(sign*2.46, 0, -.72, .49)
    for y, w, d, h, colour in ((2.044, 2.16, .19, .088, frame), (2.135, 2.59, .66, .119, frame),
                               (2.205, 2.64, .685, .021, trim), (2.1, 2.61, .685, .023, ink)):
        steel(colour, 0, y, d*.36, w, h, d)
    steel("afaba3", 0, .008, 0, 2.01, .016, .19)
    steel(ink, 0, .002, .63, 4.07, .006, .166)
    for i in range(128):
        steel("b4b1a7", i*.0316-2, .007, .63, .015, .009, .161, shape="flat")
    part("fabric", "807f7c", 0, .004, -.68, 2.23, .008, 1.16)
    for i in range(39):
        box(frame, 0, .009, -.123-i*.029, 2.18, .005, .006, shape="flat")


def planter(x, y, z, w):
    if high_detail:
        return products.ficus(x, y, z, w)
    with at(x, y, z):
        h = 1.24*w
        part("stone", "fffaf6", 0, h/2, 0, w, h, w)
        box("463626", 0, h, 0, .91*w, .009, .91*w)
        for i in range(10):
            a = i*2.4
            height = w*(2.27-i*.142)
            r = drift(.28, .48)*w
            end = (cos(a)*r, h+height, sin(a)*r)
            rod("797143", (cos(a)*.09*w, h, sin(a)*.09*w), end, w*.023, "paint")
            for j in range(8):
                az = a+j*2.4
                v = 1-.105*j
                with at(end[0]*v, h+height*v, end[2]*v, az):
                    col = pick(("486126","6e803c","3f5425","728235","577228"))
                    part("leaf", col, 0, .08*w, .246*w, .213*w, .039*w, .816*w,
                         tilt=drift(-.71, .31), roll=drift(-.51,.51), shape="oval")


def files(x, y, z, count, size=.068):
    for i in range(count):
        u = x+size*i
        c = pick(("53626b", "454748", "59615b", "f9eee2", "c6bdb0"))
        box(c, u, y+.147, z, size-.004, .294, .246)
        box(paper, u, y+.19, z+.124, size*.67, .117, .003, shape="flat")
        if high_detail:
            box("788383", u, y+.214, z+.127, size*.517, .018, .003, shape="flat")
        tube(ink, u, y+.045, z+.123, .019, .006, tilt=pi/2)


def shelf(x, y, z):
    if joinery:
        fittings.register_shelf(x,y,z)
        # Preserve subsequent random choices from the original study.
        for _ in range(5):
            for _ in range(pick((7,10,14,16))):
                pick(range(5))
        return
    with at(x, y, z):
        for side in (-.619, .619):
            box("bcad96", side, 1.046, 0, .044, 2.092, .388)
        box("aa9c88", 0, 1.046, -.183, 1.224, 2.092, .022)
        for i in range(6):
            if high_detail:
                part("oak", "c4c6c6", 0, .068+i*.4, 0, 1.22, .039, .381)
            else:
                box("cebfa9", 0, .068+i*.4, 0, 1.22, .039, .381)
            if i < 5:
                files(-.533, .088+i*.4, .037, pick((7,10,14,16)))


def computer(x, y, z, turn=0):
    if high_detail:
        return products.monitor(x, y, z, turn)
    with at(x, y, z, turn):
        box(ink, 0, .011, .026, .254, .022, .172)
        steel("555453", 0, .118, .049, .065, .222, .042, tilt=.18)
        box("313234", 0, .276, 0, .532, .322, .031, tilt=-.128)
        box("454344", 0, .255, .029, .344, .176, .033, tilt=-.128)
        box("181c1d", 0, .276, -.017, .51, .299, .004, tilt=-.128)
        for k in range(12):
            box(ink, k*.018-.096, .299, .051, .009, .029, .004, shape="flat")
        box(ink, 0, .011, -.34, .416, .022, .133)
        for k in range(4):
            box("62625f", 0, .023, -.386+.03*k, .387, .007, .023)


def chair(x, y, z, turn=0):
    if high_detail:
        return products.task_seat(x, y, z, turn)
    with at(x, y, z, turn):
        tube(frame, 0, .245, 0, .074, .402)
        for j in range(5):
            with at(0, 0, 0, 2*pi*j/5):
                steel(frame, 0, .103, .14, .035, .034, .28, tilt=.125)
                tube(ink, 0, .042, .257, .084, .046, roll=pi/2)
        part("fabric", "57595c", 0, .457, 0, .496, .084, .496)
        part("fabric", "505559", 0, .802, -.247, .48, .672, .086, tilt=-.174)
        for u in (-.274, .274):
            steel(ink, u, .536, 0, .024, .226, .054)
            part("fabric", "666663", u, .657, 0, .072, .032, .252)


def office(x, y, z):
    with at(x, y, z):
        shelf(-1.32, 0, -2.04)
        shelf(.14, 0, -2.04)
        for u in (-1.24, 1.16):
            if high_detail:
                part("oak", white, u, .757, 0, 1.91, .052, .743)
            else:
                box(wood, u, .757, 0, 1.91, .052, .743)
            for k in (-.83, .83):
                steel(frame, u+k, .365, 0, .043, .73, .63)
            computer(u, .784, .019, .22)
            chair(u+.13, 0, -.75, -.29)
        planter(-1.927, .784, .06, .211)
        strip(0, 2.766, -.49, 1.83)
        lamp(0, 2.45, -.213, 1.53, 4.2)


def facade():
    for floor in range(2):
        y = 3*floor
        for start, n, sill, ht in ((-11, 2, 0, 3), (-9, 5, 0, .731), (-9, 5, 2.58, .42), (-4, 1, 0, 3)):
            box("73685b", start+n/2, y+sill+ht/2, .511, n, ht, .224, shape="flat")
            rows = 3 if ht == 3 else 1
            for j in range(rows):
                for i in range(n):
                    skin(start+i+.5, y+sill+(j+.5)*ht/rows, .713, 1, ht/rows, pins=True,
                         tint=pick(("e5e0dc", "e1deda", "e7e1dc")))
        glazing(-9, y+.731, .547, 5, [1.849], blinds=[13, 13, 12, 8, 8] if floor else [17, 16, 16, 14])
        steel(trim, -6.5, y+.722, .617, 5.12, .056, .255)
        steel(frame, -6.5, y+2.557, .606, 5.096, .039, .218)
        office(-6.5, y, -.21)
        if high_detail:
            box("c9c4b8", -7, y+2.894, -1.05, 8, .212, 3.32)
        else:
            box("c9c4b8", -7, y+2.894, -1.65, 8, .212, 4.52)
    for i in range(5):
        screen(-10.15, .55+i, .713)
    for x in (-10.9,):
        box("dad3c8", x, 3, -1.641, .199, 6, 4.514)
    box("c3bbb2", -7.49, 3, -2.63 if high_detail else -3.91, 7.06, 6, .18)
    for h, ht in ((.224,.448), (2.844, .313), (4.516, 2.962)):
        box("d6cdbe", -3.208, h, -1.266 if high_detail else -1.95, .19, ht, 2.71 if high_detail else 4.07)
    steel(frame, -7, 6.046, .281, 8.11, .092, .92)
    steel(trim, -7, 6.086, .291, 8.14, .034, .953)
    steel("b4b1a7", -7.33, 6.438, -.821, 2.141, .876, 1.31)
    for j in range(14):
        steel(frame, -6.743, 6.103+.055*j, -.152, .802, .028, .082, tilt=.34)
    for u in (-8.38, -7.23, -6.29):
        steel(trim, u, 6.411, -.145, .023, .819, .03)
    # Enclosed link across the service lane.
    box("92918c", 6.5, 2.85, -1.503, 7, .3, 3.04)
    box("bfbbad", 6.5, 5.145, -1.503, 7, .246, 3.04)
    for y in (2.839, 5.13):
        steel(frame, 6.5, y, .039, 7, .258, .14)
        steel(trim, 6.5, y+.112, .11, 7, .028, .062)
    for z in (0, -3):
        glazing(3, 3, z, 7, [1.56, .44])
    for u in (4.39,7.71):
        strip(u, 5.01, -1.13, 2.15)
        lamp(u, 4.75, -1.46, 1.2, 3)
    fold(3, 5.26, -1.27, 8, .74)
    glazing(3, 6, -1.29, 8, [1.44], blinds=(4, 3))
    fold(3, 7.44, -1.27, 8, .74)
    box("a6a296", 7, 6.031, -3.49, 8, .114, 4.4)
    box("b8ad96", 7, 7, -5.66, 8, 2.71, .142)
    steel(trim, 7, 8.221, -1.39, 8.04, .081, .432)
    for u in (3.53, 3.98, 6.71):
        tube(silver, u, 8.504, -1.95, .241, 1.263)
        tube(frame, u, 9.085, -1.95, .271, .114)
        tube(trim, u, 9.142, -1.95, .297, .069)
    for x in (4.05, 6, 8):
        strip(x, 7.73, -2.29, 1.61)


def counter():
    if high_detail:
        return products.front_desk()
    with at(-3.602, 0, -5.021):
        for i in range(4):
            high = 1.078 if i < 3 else .763
            u = i+.5
            steel("464240", u, .059, -.373, .999, .118, .634)
            box("ad9f8b", u, .055+high/2, -.364, .998, high-.11, .653)
            part("enamel", "ffffff", u, .051+high/2, -.019, .99, high-.102, .042)
            box(white, u, high+.021, -.345, .999, .042, .784)
        box(white, 3.5, .784, -.949, .999, .042, .427)
        box("b6ada3", 3.966, .389, -.949, .067, .779, .427)
        box(white, 1.63, .784, -.9, 2.732, .042, .406)
        for u, turn in ((1.404,-.09), (1.977,.12)):
            computer(u, 1.12, -.39, turn)
        chair(3.037, 0, -1.183, -.48)
        planter(.28, 1.12, -.169, .203)
        # A trailing vine over the guest side and a small framed print.
        for j in range(4):
            px = .17+j*.049
            rod("7e8742", (.28, 1.302, -.169), (px, 1.159, .079), .009, "paint")
            for k in range(9-j):
                x = px+.048*sin(k*1.72+j)
                h = 1.155-.059*k
                rod("7e8742", (px, h, .079), (px, h-.057, .082), .006, "paint")
                part("leaf", pick(("6a853a","789339","89a83a")), x, h, .094, .049, .106, .012,
                     tilt=-.362, roll=1.29*sin(k*1.72+j), shape="oval")
        box(wood, .634, 1.218, -.172, .244, .19, .028, tilt=-.216)
        box("bcba9d", .634, 1.221, -.154, .202, .151, .012, tilt=-.216)
        box("869b9e", .634, 1.237, -.147, .174, .092, .01, tilt=-.216)
        box(ink, 2.211, 1.18, -.104, .074, .12, .074)
        for k in range(3):
            tube(pick(("ab9e8e","bb844b","51595e")), 2.197+.016*k, 1.255, -.1, .01, .156, roll=(k-1)*.164)
        for j in range(3):
            y = 1.131+j*.083
            box(ink, 2.58, y, -.358, .384, .016, .271)
            box(white, 2.58, y+.028, -.357, .338, .04, .244)
        for u in (2.397, 2.763):
            box(frame, u, 1.209, -.282, .014, .181, .032)
        tube(silver, .942, 1.271, -.291, .092, .302)
        tube(ink, .942, 1.433, -.291, .081, .037)
        for j in range(2):
            box(frame, 3.124, .909+.072*j, -.579-.18*j, .079, .069, .067, tilt=-.45)
        for k in range(4):
            for j in range(3):
                box("95928c", 3.176+.034*j, .897+.016*k, -.603-.029*k, .027, .013, .023, tilt=-.45)
        tube(white, 3.592, .874, -.345, .116, .143, "paint")
        tube("634233", 3.592, .947, -.345, .105, .004, "paint")
        box(ink, 3.213, .889, -.68, .253, .061, .197, tilt=-.45)
        box(frame, 3.124, .935, -.672, .057, .057, .237, tilt=-.45)
        box(ink, 3.791, .82, -.28, .222, .029, .167, turn=-.23)


def stairs():
    for i in range(18):
        h = (i+1)/6
        z = -7.46-i*.286
        box("a29a8c", 1.261, h/2, z, 1.614, h, .286)
        part("stone", "fffaf6", 1.261, h-.022, z+.012, 1.624, .044, .305)
        steel(trim, 1.261, h-.016, z+.159, 1.63, .032, .022)
    for x in (.522, 1.993):
        for i in (0, 4, 9, 13, 17):
            tube(trim, x, (i+1)/6+.47, -7.46-i*.286, .053, .94)
        for j in range(5):
            h = .232+j*.211
            rod(silver, (x, h, -7.16), (x, h+3, -12.308), .055 if j==4 else .023)
    box("cfc7b8", 1.251, 2.878, -13.49, 4.49, .244, 2.412)
    for x in (2.056, 2.821, 3.402):
        tube(trim, x, 3.479, -12.386, .041, .958)
    for i in range(5):
        tube(silver, 2.721, 3.094+.209*i, -12.386, .048 if i==4 else .022, 1.347, roll=pi/2)


def lobby():
    part("floor", "d2ccbf", 0, -.064, -8, 6, .128, 16, shape="flat")
    for x in (-4.001, 4.001):
        part("floor", "d2ccbf", x, -.064, -10, 2.002, .128, 12, shape="flat")
    box("726f68", -7, -.072, -1.747, 8, .144, 4.892)
    box("d8d0bf", -.074, 6.12, -8, 10.01, .24, 16)
    for x in range(-4, 5):
        box("807b72", x, 5.996, -8, .009, .009, 16, shape="flat")
    for j in range(16):
        box("7a766e", 0, 5.995, -j-.5, 9, .009, .009, shape="flat")
    for x in (-4.906, 4.605):
        box("bfb4a6", x, 3, -10, .201, 6, 12)
        with at(x, 0, -4, pi/2):
            for j in range(12):
                for k in range(4):
                    skin(.5+j, .75+1.5*k, .186 if x < 0 else -.098, 1, 1.5)
            steel(frame, 6, .061, .207 if x < 0 else -.207, 12, .122, .036)
    for u in (3,):
        box("c0b9ab", u, 3, -4.124, 2.063 if u<0 else .19, 6, .249)
    with at(-4.3, 0, -4.015):
        glazing(0, 0, 0, 1, [2, 1, 2, 1])
    glazing(3, 0, -4.021, 2, [2, 1, 2, 1], blinds=(6, 5))
    for y in (0, 3):
        glazing(-4.64, y, -7.34 if not y else -5.438, 4, [2.77],
                blinds=(14, 14, 14, 4), privacy=not y)
    for x in (-3.82, -2.4, -1.03):
        shelf(x, 0, -9.573)
    box("bdb4a1", -2.16, 3, -10.58, 4.85, 6, .287)
    box("beb6a9", -2.253, 2.867, -7.921, 4.834, .266, 5.12)
    for j in range(4):
        steel("787e84", -4.14+j, 2.892, -5.349, .996, .449, .096)
    office(-2.39, 3, -6.246)
    box("b5ab99", -.122, 3, -11.614, 1.005, 6, 7.772)
    for i in range(4):
        skin(-.122, .75+1.5*i, -7.708, 1.016, 1.5)
    if not joinery:
        box(ink, -.584, 1.369, -7.579, .097, .185, .052)
        tube("ffb034", -.584, 1.414, -7.546, .032, .013, "light", tilt=pi/2)
    counter()
    with at(.592, 0, -1.192):
        stairs()
    glazing(.39, 0, -15.855, 4, [2, 1, 2, 1])
    for x in (-3.55,-1.522):
        strip(x, 2.732, -6.036, 1.438)
        lamp(x, 2.38, -6.158, 1.292, 3.9)
    for i in range(3):
        z = -4.548-2.938*i
        if high_detail:
            strip(1.644, 3.852, z, 2.294, 2.148)
        else:
            strip(1.43, 4.152, z, 2.312, 1.848)
        lamp(1.35, 3.918, z, 1.666, 5)
    for z in (-1.572, -10.66, -13.49):
        strip(1.38, 5.984, z, 1.717)
        strip(-1.51, 5.984, z, 1.72)
    strip(3.21, 2.754, -13.5, 1.243)
    lamp(3.229, 2.5, -12.984, 1.11, 3.04)
    if high_detail:
        return products.waiting_seats()
    for i in range(3):
        z = -4.715-.617*i
        part("fabric", "638c99", 2.355, .457, z, .579, .107, .578)
        part("fabric", "638c99", 2.581, .672, z, .095, .523, .578, roll=-.185)
        for x in (2.137, 2.527):
            tube(silver, x, .229, z+.235, .032, .458)
            tube(silver, x, .229, z-.235, .032, .458)
        for x in (2.114, 2.547):
            tube(trim, x, .54, z+.306, .024, .226)
        tube(silver, 2.331, .653, z+.306, .033, .451, roll=pi/2)


def court():
    part("grade", "6f695e", 0, -.182, 0, 96, .29, 96, shape="flat")
    for i in range(-15, 13):
        for j in range(-9 if i >= 3 else 0, 8):
            part("stone", pick(("ffffff", "f8f6f4", "e5e5e5", "f2f3f4")),
                 i+.5, -.0295, j+.5, .991, .057, .991)
    for x in (-17, 14):
        box("666864", x, 3.5, -15, 5, 7, 9)
    box("978b7a", 0, 1.434, -28, 54, 3, 1)



def inner_door(x, z, turn):
    if joinery:
        return
    with at(x, 0, z, turn):
        box(frame, 0, 1.21, 0, 1.134, 2.42, .12)
        box("988e7a", 0, 1.047, .057, 1.003, 2.049, .03)
        box("404749", 0, 2.236, .064, .981, .196, .02)
        box(frame, .274, 1.443, .079, .252, 1.068, .028)
        box("505b5e", .274, 1.443, .094, .215, 1.032, .007)
        box(trim, -.345, .99, .107, .052, .207, .063)
        tube(silver, -.284, 1.043, .162, .025, .163, roll=pi/2)
        box("4a5054", -.721, 1.489, .028, .217, .121, .059)
        for h in (1.497, 1.471):
            box("d2c9b8", -.722, h, .06, .139, .009, .004)


def details():
    for z in (-6.77, -9.405, -11.88, -14.33):
        inner_door(4.385, z, -pi/2)
    box("ada493", .651, 3, -10.882, .571, 6, 6.249)
    for i in range(3):
        with at(.956, 0, -7.76-i*2.151, pi/2):
            for j in range(4):
                skin(1.075, .75+j*1.5, .033, 2.151, 1.5, .037)
    for x in (-4.65, -3.64, -2.64, -1.64, -.64):
        steel(trim, x, 3.125, -5.3, .022, .02, .014)
    steel(trim, -2.644, 3.124, -5.291, 4.037, .025, .039)
    steel(ink, -2.644, 2.666, -5.292, 4.037, .026, .039)
    for z in (-7.68, -9.78,-11.541):
        strip(3.229, 5.995, z, 1.433)
    # Return wall and privacy glass to the left of the desk.
    with at(-3.065, 0, -.393, pi/2):
        glazing(0, .45, 0, 2 if high_detail else 3, [2.242], blinds=(3, 5, 5), privacy=True)
    for i in range(8):
        part("stone", "fffaf6", -10.5+i, .246, .727, .992, .489, .038)
    steel(trim, -7, .507, .727, 8, .029, .054)
    # Local transition to the double-height lobby and bridge.
    steel(frame, -2.964, 3, .341, .122, 6, .69)
    for x in (-3.723, -2.283):
        lamp(x, 1.851, -8.288, .61, 2.97)
    lamp(-1.082, 1.919, -3.015, 1.24, 4.81, "ffedd1")
    lamp(2.804, 2.491, -8.796, .981, 4.19)
    lamp(2.17, 4.86, -13.467, 1.161, 3.91)
    if not high_detail:
        planter(2.253, 0, -4.127, .464)
    # Low cabinets break the view into the admin area.
    for i in range(0 if joinery else 2):
        u = -1.809+i*.541
        box("c9c4b9", u, .941, -8.119, .535, 1.88, .536)
        steel(frame, u+(.196 if i==0 else -.196), .997, -7.834, .014, .181, .032)
    planter(-3.371, 0, -8.264, .406)
    planter(-3.088, 3.784, -6.022, .176)
    planter(-1.211, 3, -5.89, .418)
    # Finish the upper recess and the wall beside the stair.
    for j in range(2):
        skin(-.112, 3.75+1.5*j, -5.302, 1.038, 1.5, 2.43)
    skin(-.112, 2.832, -5.302, 1.038, .341, 2.43)
    for i in range(4):
        skin(.671, .75+1.5*i, -7.713, .628, 1.5)
    inner_door(.193, -7.634, 0)
    # Indoor screen and a pair of tall volumes visible through the back windows.
    glazing(.39, 0, -14.599, 4, [2.26, .74, 2.34, .66])
    for u in (-1.71, 5.806):
        box("8b8980", u, 3.016, -17.089, 4.042, 6.032, 2.171)
    for j in range(6):
        box("626663", 4.778, .5+j, -9.276, .366, .998, 10.553)
    # Enclose the route to the link and give the upper wing a soffit.
    for j in range(9):
        for h in range(3):
            with at(4.671, 0, -4-j, pi/2):
                skin(.5, h+.5, .411, 1, 1)
    box("b3aca4", 7.058, 5.591, -3.523, 8.058, .815, 4.658)
    box("384650" if high_detail else "a3a29b", 7.058, 7.842, -3.512, 8.058, .317, 4.647)
    fold(3, 5.271, -1.009, 8, .84)
    for j in range(4):
        with at(5.056, 0, -4.333-2.428*j, pi/2):
            strip(1.222, 2.291, .119, .811)
            lamp(1.244, 2.211, .256, .682, 2.041)


def landscaping():
    # Thin branch silhouettes around the court and in glazing reflections.
    for x, z in ((-13.979,-.63), (-13.982,-3.22), (8.203,-16.787), (2.417,-20.221),
                 (-5.033,13.988), (-1.627,16.372), (5.88,15.137), (9.235,12.663)):
        h = drift(4.967, 7.742)
        with at(x, 0, z):
            tube("59493b", 0, h*.36, 0, .151, h*.72, "paint")
            for i in range(31):
                a = i*2.39
                f = 1-i/48
                r = drift(1.431,2.52)*f
                end = (sin(a)*r, h*(.341+i*.021), cos(a)*r)
                rod("625444", (0, end[1]*.642, 0), end, .057*f, "paint")
                for j in range(17):
                    part("leaf", pick(("6e682d","64663a","868537","515d38","86794b")),
                         end[0]+drift(-.58,.58),end[1]+drift(-.691,.754),end[2]+drift(-.609,.654),
                         drift(.167,.437), .124, drift(.239,.613), turn=j, tilt=drift(-1,1), shape="oval")
    for i in range(183):
        x = drift(-11.882, 4.433)
        z = drift(.768, 2.706) if x < -3 else drift(3.144, 4.847)
        part("leaf", pick(("b78c40", "785930", "81612d")), x, .002, z, .044, .014, .096,
             turn=drift(-3,3), shape="oval")


if __name__ == "__main__":
    import sys
    joinery = sys.argv[1:] == ["--joinery"]
    if joinery:
        from joinery import fittings
    if joinery or sys.argv[1:] == ["--detail"]:
        from detail import products
        high_detail = True
        products.prepare()
    elif sys.argv[1:]:
        raise SystemExit("usage: atrium.py [--detail|--joinery]")
    court()
    facade()
    lobby()
    portal()
    details()
    if high_detail:
        products.architecture(joinery)
        if joinery:
            fittings.build()
    else:
        landscaping()
    export(high_detail, joinery)
