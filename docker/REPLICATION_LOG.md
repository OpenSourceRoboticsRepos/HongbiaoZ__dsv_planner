---
venue: IROS
year: 2021
repo: HongbiaoZ__dsv_planner
url: https://github.com/HongbiaoZ/dsv_planner
commit: 5ad721d
paper: "DSVP: Dual-Stage Viewpoint Planner for Rapid Exploration by Dynamic Expansion"
languages: C++
ros: ROS 1 Noetic
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, .dockerignore, docker/run_dsvp.sh, docker/dsvp_headless.launch, docker/metrics.py
base_image: osrr/hongbiaoz__autonomous_exploration_development_environment:demo (ICRA 2022 replication image, FROM osrf/ros:noetic-desktop-full)
gpu_required: "no"
data: downloaded CMU development environment models (Google Drive zip, 457 MB; garage + indoor from the base image, campus added)
demo: headless gzserver + CMU development environment; DSVP explores indoor / campus / garage until it prints Exploration completed; prints explored volume, traveling distance and planning time over time
run_command: docker build --network=host --progress=plain -t osrr/hongbiaoz__dsv_planner:demo . && docker run --rm --cpus=3 --name osrr_dsvp -e ROS_DOMAIN_ID=278 [-e WORLD=indoor|campus|garage] osrr/hongbiaoz__dsv_planner:demo
result: success
result_detail: "DSVP completed all three paper environments (1 run each): indoor 605 s / 1047 m / 4256 m3 = 7.0 m3/s (paper 6.8); campus 1364 s / 2623 m / 46 122 m3 = 33.8 m3/s (paper 33.6, 1427 s / 2636 m); garage 2331 s / 4150 m / 37 715 m3 = 16.2 m3/s (paper 16.4, 2830 s / 4952 m); TARE in the same setup: garage 18.3 m3/s, indoor 7.8 m3/s"
fixes: headless launch copy without RViz (upstream explore_*.launch starts it unconditionally); catkin_simple/test dummy packages removed before catkin_make; DSVP has no completion topic, so completion is detected from the 'Exploration completed' log line; campus model fetched via Google Drive confirm=t
image_size: 5.6 GB (0.7 GB on top of the 4.9 GB base)
build_minutes: 2
work_minutes: 95
date: "2026-12-06"
---

## Summary

DSVP (noetic branch, HEAD 5ad721d) builds as an overlay workspace on top of the CMU Autonomous Exploration Development
Environment image from the ICRA 2022 replication done earlier today. That image provides the vehicle simulator, terrain
analysis, local planner, visualization tools and the garage/indoor models. The DSVP layer adds octomap and glog,
downloads the campus model, and compiles the workspace in about 65 s with -j3. The build worked on the first try. I ran
DSVP headless (gzserver only, no RViz), CPU only, with `--cpus=3`, in the paper's three simulation environments
(indoor, campus, garage), using the upstream per-environment parameter files. All three runs reached "Exploration
completed". The exploration efficiency (explored volume / time, the metric of the paper's Table II) matches the paper
closely: 7.0, 33.8 and 16.2 m3/s, against 6.8, 33.6 and 16.4 in the paper. Campus time and distance are almost
identical to the paper's (1364 s / 2623 m against 1427 s / 2636 m). TARE runs from the ICRA 2022 replication used the
same setup (same base image, start point and visualizationTools metrics). TARE explored more volume and was slightly
more efficient in garage and indoor.

## Repository

- `src/dsvplanner/dsvplanner`: the `dsvplanner` node with the `drrtPlannerSrv` service. It contains the dynamic
  RRT (exploration stage), the dual-state graph (relocation stage), frontiers and the occupancy grid.
- `src/dsvplanner/dsvp_launch`: `exploration` interface node (calls the planner, sends goals to `graph_planner`,
  publishes `/runtime`), `explore_<env>.launch`, and `config/exploration_<env>.yaml` / `octomap_<env>.yaml` for
  indoor, campus, garage, tunnel, forest and matterport.
- `graph_planner`, `graph_utils`, `misc_utils`, plus vendored `volumetric_mapping/octomap_world`, `minkindr(_ros)`,
  `kdtree`, `catkin_simple`.
- No Dockerfile, no tests. It needs the development environment, which is a separate repository.

## Steps

1. Read the README, launch/config files and `exploration.cpp`. I downloaded the paper (authors' PDF,
   frc.ri.cmu.edu/~zhangji/publications/IROS_2021.pdf). The simulation experiments use indoor, campus and garage,
   at 2 m/s with a 0.35 m octomap and 10 runs per method. Table II gives efficiency (m3/s) and Table III runtime. The
   text gives the completion time and distance (indoor 1384 m / 912 s, campus 2636 m / 1427 s, garage 4952 m / 2830 s).
2. Dockerfile `FROM osrr/hongbiaoz__autonomous_exploration_development_environment:demo` (BASE build-arg). It adds
   `ros-noetic-octomap-ros`, `octomap-msgs`, `libgoogle-glog-dev` and `libgflags-dev`, and re-downloads the
   environments zip from Google Drive (`confirm=t`) to unzip `campus`. It copies `src/` to `/dsvp_ws` and deletes
   `catkin_simple/test` (it holds dummy packages foo/bar/baz that catkin would otherwise pick up). Then it runs
   `catkin_make -j3` against `/ws/devel`. The build succeeded the first time (catkin step 65 s).
3. `docker/dsvp_headless.launch`: the same nodes and parameters as `explore_<env>.launch` (`dsvplanner`,
   `exploration`, `graph_planner` + graph visualization), but without RViz. Upstream starts RViz unconditionally.
4. `docker/run_dsvp.sh` starts roscore on 11578 and Gazebo on 11623. It reuses the base image's
   `/ws/docker/system_headless.launch` (no joystick, RViz or camera sensor), waits for the lidar, then starts DSVP and
   `docker/metrics.py`. DSVP publishes no completion topic. The interface node prints "Exploration completed,
   returning home" when the planner service answers mode 2. The script watches for that line and stops the
   measurement there. It also stops with the paper's stall rule (< 10 m in 300 s) or at TIMEOUT. `/runtime` is in
   seconds and the planning time of one iteration. The metrics script prints it in ms.
5. Ran indoor (to check the setup), then garage, then campus. One run each, sequentially, with `--cpus=3`. The
   container used about 1.1 to 1.7 cores.

## Result

Times are simulated seconds since the vehicle started moving. Gazebo ran at about real time. Host load (uptime) was
5 to 7 during indoor, 5 to 16 during garage and 11 to 14 during campus, with other replications in parallel.

| Environment | Ended | Time (s) | Distance (m) | Explored vol. (m3) | Efficiency (m3/s) | Mean planning time | Wall |
|---|---|---|---|---|---|---|---|
| indoor | Exploration completed | 604.8 | 1046.7 | 4256 | 7.0 | 486 ms (196 it.) | 641 s |
| campus | Exploration completed | 1363.6 | 2623.4 | 46 122 | 33.8 | 595 ms (257 it.) | 1621 s |
| garage | Exploration completed | 2330.6 | 4149.9 | 37 715 | 16.2 | 641 ms (618 it.) | 2699 s |
| Paper DSVP indoor (avg 10 runs) | completed | 912 | 1384 | - | 6.8 | 0.81 s | |
| Paper DSVP campus | completed | 1427 | 2636 | - | 33.6 | 1.03 s | |
| Paper DSVP garage | completed | 2830 | 4952 | - | 16.4 | 0.72 s | |
| TARE garage (ICRA 2022 replication, same setup) | completed | 2294 | 4314 | 41 972 | 18.3 | 258 ms | |
| TARE indoor (same setup) | completed | 681 | 1233 | 5282 | 7.8 | 331 ms | |
| Paper baselines (Table II), m3/s | | | | | NBVP / MBP / GBP: indoor 1.2/3.3/3.6, campus 11.1/11.7/12.1, garage 0.9/2.8/6.0 | | |

Explored volume vs time and distance (fraction of the final volume):
- indoor: 50% at 151 s / 254 m, 80% at 449 s / 780 m, 90% at 476 s / 828 m, 99% at 556 s / 964 m
- campus: 50% at 408 s / 807 m, 80% at 1012 s / 1958 m, 90% at 1081 s / 2094 m, 99% at 1282 s / 2462 m
- garage: 50% at 617 s / 1179 m, 80% at 1405 s / 2626 m, 90% at 1843 s / 3427 m, 99% at 2172 s / 4000 m.
  The vehicle covered heights from 0.7 to 18.1 m (all floors).
- DSVP and TARE in garage, explored volume (m3) at the same time: 300 s 8397 vs 10 174; 600 s 17 990 vs 19 319;
  900 s 25 682 vs 23 477; 1200 s 27 851 vs 27 259; 1800 s 33 177 vs 34 185; 2200 s 37 689 vs 40 886.
  TARE reached DSVP's final indoor volume (4256 m3) at 446 s / 814 m, against 605 s / 1047 m for DSVP.

```
[demo] DSVP world=campus timeout=2400s ROS_MASTER_URI=http://localhost:11578 GAZEBO_MASTER_URI=http://localhost:11623
[demo] simulation stack up (gzserver, vehicleSimulator, localPlanner, terrainAnalysis, visualizationTools)
[metrics] t=61s dist=120.8m explored_volume=6906m3 planner_runtime=263ms
...
[metrics] t=1321s dist=2541.6m explored_volume=45839m3 planner_runtime=1240ms
[metrics] DSVP exploration completed at t=1363.6s dist=2623.4m volume=46122m3
[metrics] FINAL t=1363.6s dist=2623.4m explored_volume=46122m3 efficiency=33.8m3/s mean_planner_runtime=595ms (n=257)
[dsvp] planning iterations: 286
[demo] wall time 1621s, status: finished, host load: 14.15 11.94 11.55
[demo] RESULT: PASS (DSVP explored campus and reported completion)
```
```
[metrics] DSVP exploration completed at t=2330.6s dist=4149.9m volume=37715m3
[metrics] FINAL t=2330.6s dist=4149.9m explored_volume=37715m3 efficiency=16.2m3/s mean_planner_runtime=641ms (n=618)
[demo] wall time 2699s, status: finished, host load: 12.14 16.32 14.89
[demo] RESULT: PASS (DSVP explored garage and reported completion)
```
```
[metrics] FINAL t=604.8s dist=1046.7m explored_volume=4256m3 efficiency=7.0m3/s mean_planner_runtime=486ms (n=196)
[demo] RESULT: PASS (DSVP explored indoor and reported completion)
```

## How to reproduce

```
# 1. base image (development environment), see ICRA/2022/HongbiaoZ__autonomous_exploration_development_environment.md
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/HongbiaoZ__autonomous_exploration_development_environment.git
cd HongbiaoZ__autonomous_exploration_development_environment
docker build --network=host --progress=plain -t osrr/hongbiaoz__autonomous_exploration_development_environment:demo .
# 2. DSVP
cd ..
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/HongbiaoZ__dsv_planner.git
cd HongbiaoZ__dsv_planner
docker build --network=host --progress=plain -t osrr/hongbiaoz__dsv_planner:demo .
docker run --rm --cpus=3 --name osrr_dsvp -e ROS_DOMAIN_ID=278 osrr/hongbiaoz__dsv_planner:demo                   # garage (~45 min)
docker run --rm --cpus=3 --name osrr_dsvp -e ROS_DOMAIN_ID=278 -e WORLD=indoor osrr/hongbiaoz__dsv_planner:demo    # ~11 min
docker run --rm --cpus=3 --name osrr_dsvp -e ROS_DOMAIN_ID=278 -e WORLD=campus osrr/hongbiaoz__dsv_planner:demo    # ~27 min
# keep logs, metrics_*.txt, trajectory_*.txt, curve.csv: -v $PWD/out:/tmp/demo
```
Build logs, run logs (`run_<env>.log`), outputs (`out_<env>/`, with curve.csv) and the paper PDF/text are in
/data/ecervera/replication_scratch/HongbiaoZ__dsv_planner.

## Limitations / notes

- The paper averages 10 runs per environment and I did one run each, so the numbers are single samples. Efficiency
  matches the paper within 3% in all three environments. Garage and indoor finished faster than the paper's
  averages (2331 against 2830 s, 605 against 912 s) and also explored less volume. Garage and indoor completion
  distances are shorter as well, probably because of run-to-run variance and newer development environment code (the
  paper does not give explored volumes, so this cannot be checked directly).
- The DSVP runs declare completion with less explored volume than TARE in the same environments (garage 37 715 against
  41 972 m3, indoor 4256 against 5282 m3). TARE was also a little more efficient (18.3 against 16.2 m3/s in garage,
  7.8 against 7.0 indoor). These are one run each, on a loaded host, with the pinned TARE melodic-noetic HEAD, which
  is newer than both papers. Later CMU work reports TARE outperforming DSVP, which agrees with this.
- I did not run the NBVP/MBP/GBP baselines (not readily available in this setup). Their numbers above are copied from
  the paper's Table II. I also did not run the tunnel, forest, Matterport and Unity environments, or the real-robot
  experiment.
- Planning times (0.49 to 0.64 s mean) are lower than the paper's Table III (0.72 to 1.03 s on a 4.1 GHz i7). This
  host was loaded (load 5 to 16), so the comparison is not reliable.
- The vehicle starts at the development environment's default pose (0, 0). The paper's start points are only
  shown in its figures.
- CPU only (host GPU down). No GPU is needed.
- The image depends on the locally built ICRA 2022 replication image (`BASE` build-arg). It is not self-contained.

## Maintenance (2026-12-20)

- The GHCR image build (GitHub Actions, osrr-docker.yml) failed because the default base image, osrr/hongbiaoz__autonomous_exploration_development_environment:demo, exists only on a local host. BASE now defaults to the same image as published on GHCR (ghcr.io/opensourceroboticsrepos/hongbiaoz__autonomous_exploration_development_environment:demo); the local tag still works with --build-arg BASE=... . That base image is built from osrf/ros:noetic-desktop-full, whose ROS apt source (http://snapshots.ros.org/noetic/final/ubuntu) now answers 403 Forbidden, so the Dockerfile also replaces that source with http://packages.ros.org/ros/ubuntu (focal) and the current ROS signing key. The result above is unchanged.
- CI result: GitHub Actions run 50681543881 succeeded; image pushed to ghcr.io/opensourceroboticsrepos/hongbiaoz__dsv_planner:demo.
