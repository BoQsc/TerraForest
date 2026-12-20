<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 joint contact follow-up · Arm motion

20 December 2026 · [Pile results and architecture decision](RUNTIME_M2_JOINT_CONTACT.md#architecture-decision) · [Measured hand movement](RUNTIME_M2_JOINT_CONTACT.md#hand-regression)

**Historical decision.** The [follow-up](RUNTIME_M2_ARTICULATED_CONTACT.md)
failed its safety and replay checks. The custom solver investigation is closed.

**Finding at the time.** The partial wake worked. The position correction failed.
Six steps before each large hand jump, the recorded arm angles already
made the right hand overlap its owner's torso. Moving the bodies without
turning them cannot clear that contact within the experimental solver's
joint allowance. All eight actors, 120 members and 112 links were active
at both sampled steps. Neither sample had a missing link to restore.

| Ground test, actor slot 4 | Step | Unchanged minimum clearance | JC2 minimum depth inside torso | Later peak hand motion |
|---|---:|---:|---:|---:|
| Push all eight actors | 757 | 72.790 mm | 60.566 mm | 431.109 mm at 763 |
| Lower the support after a single head impulse | 1,015 | 89.122 mm | 58.694 mm | 365.441 mm at 1,021 |

Both columns of distance bounds already allow every arm joint to move
within 20.010 mm in **any** direction. This includes 0.010 mm for rounding
above JC2's internal 20 mm. The independent game rule stays strictly
below 80 mm. These two samples test a specific correction method. They
cannot establish that the wider game rule is infeasible, identify the
first bad impulse or show that the jump was inevitable.

## How to reproduce the bounds

Use the original transferred shapes and recorded post-solve poses.
No engine, build or scored attempt is needed. From `TerraForest` run

```powershell
py -3.15 -B tools/check_joint_rotation.py
py -3.15 -B -m unittest discover -s tools -p "test_joint*.py"
```

The [check](../tools/check_joint_rotation.py) uses the first unchanged
private recording and the first JC2 recording in each group of the
[22-run audit](../tools/analyze_joint_contact.py). The complete audit
checks the matching repeats separately. The controls and trials have
their own recorded orientations. The code checks the full active graph
and reported hand-to-torso contact in each trial.

The shoulder, elbow and wrist form a path from Spine2 to RightHand.
Let **g** be the sum of their recorded child-anchor positions minus
their parent-anchor positions. For a hand point **p**, relative to a
stationary torso, closing the three gaps exactly moves the point to
**p − g**. Intermediate body translations cancel. If the three new
gaps are **h₁**, **h₂** and **h₃**, the point must end at

```text
p − g + h₁ + h₂ + h₃
‖h₁ + h₂ + h₃‖ ≤ 3 × 20.010 mm = 60.030 mm
```

* For JC2, use point 91 on hand piece 11 and point 5 on piece 2,
  respectively. Indices start at zero. Select 22 actual vertices
  from the single convex torso by taking extreme points in 26 local
  directions. Their convex hull fits inside the original 557-point
  torso. Enumerate its supporting planes using integer arithmetic
  on the reconstructed binary coordinates. At exact closure the
  points are at least 120.596 mm and 118.724 mm inside this smaller
  hull. Subtracting 60.030 mm gives the table. The calculation never
  joins the separate finger shapes.
* For each control, project all 1,121 hand points and all 557 torso
  points onto a separating axis. Reduce the measured clearance by
  the length of **g** and by 60.030 mm. Both results remain positive.

These are conservative bounds on the authored geometry. They do
not estimate a native contact impulse or a rendered mesh distance.

## Architecture consequence

A later translation pass cannot repair these two orientations.
The next solver must either prevent them during contact or change
rotation within the angular limits. Keep the active graph, solve
relative motion at both sides of each self or actor contact together
with pins and support, and check the resulting geometry before
accepting the pose. Use these two poses as offline rejection cases.
No solver was changed or enabled by this check. The original cost
and gameplay failures still block M2.4 and the final attempt.
