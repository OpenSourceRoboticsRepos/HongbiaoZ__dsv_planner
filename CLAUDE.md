# CLAUDE.md

## What this is

DSVP, the Dual-Stage Viewpoint Planner (Zhu, Cao, Xia, Scherer, Zhang, Wang; IROS 2021). It is a ground-vehicle
exploration planner with two stages. The exploration stage grows a dynamically expanded RRT of viewpoints inside a
local horizon (30 m x 30 m) toward local frontiers. The relocation stage keeps a sparse global graph and sends the
robot to global frontiers when no local frontier is left. It runs on top of the CMU Autonomous Exploration
Development Environment (vehicle simulator, terrain analysis, local planner), which sends `/state_estimation`,
`/registered_scan` and `/terrain_map_ext` and follows `/way_point`.

## Build (native, ROS 1 Noetic)

Build the development environment workspace first (noetic branch), then:
```
sudo apt install ros-noetic-octomap-ros libgoogle-glog-dev libgflags-dev
source <dev_env>/devel/setup.bash && catkin_make -DCMAKE_BUILD_TYPE=Release
```
Note: `src/catkin_simple/test/scenarios` contains dummy packages (foo, bar, baz). The Docker build deletes them
before catkin_make.

## Run

```
roslaunch vehicle_simulator system_garage.launch     # dev environment
roslaunch dsvp_launch explore_garage.launch          # DSVP (+ RViz)
```
Environments: indoor, campus, garage, tunnel, forest, matterport; each has `config/exploration_<env>.yaml` and
`config/octomap_<env>.yaml`.

## Architecture

- `src/dsvplanner/dsvplanner`: `dsvplanner` node (drrtp_node.cpp). It provides the `drrtPlannerSrv` service: DRRT
  exploration (drrt.cpp), the dual-state graph (dual_state_graph.cpp), frontiers (dual_state_frontier.cpp) and an
  occupancy grid (grid.cpp). The service answers mode 2 when exploration is complete.
- `src/dsvplanner/dsvp_launch/src/exploration.cpp`: the interface loop. It calls the planner, sends goals to
  `graph_planner`, publishes `/runtime` (seconds), prints "Exploration completed, returning home" and, once the
  robot is home, publishes `/stop_exploring`.
- `graph_planner`, `graph_utils`, `misc_utils`: these turn a goal into waypoints along the graph.
- `volumetric_mapping/octomap_world`, `minkindr(_ros)`, `kdtree`, `catkin_simple`: vendored third-party packages.

## Docker (replication)

- `Dockerfile`: `FROM osrr/hongbiaoz__autonomous_exploration_development_environment:demo` (the ICRA 2022
  replication image of the development environment, /ws, with the garage and indoor models). It adds octomap and
  glog, the campus model from Google Drive, and builds DSVP in `/dsvp_ws` as an overlay.
- `docker/run_dsvp.sh` (entrypoint): roscore on 11300+ROS_DOMAIN_ID, Gazebo master on 11345+ROS_DOMAIN_ID. It
  starts `/ws/docker/system_headless.launch` (gzserver only), then `docker/dsvp_headless.launch` (explore_<env> without
  RViz) and `docker/metrics.py`. The run stops on "Exploration completed", or when the vehicle has moved less than 10 m
  in 300 s (the paper's stall rule), or at TIMEOUT. The last line is `[demo] RESULT: PASS|PARTIAL|FAIL`.
- `docker build --network=host --progress=plain -t osrr/hongbiaoz__dsv_planner:demo .`
- `docker run --rm --cpus=3 --name osrr_dsvp -e ROS_DOMAIN_ID=278 [-e WORLD=indoor|campus|garage] -v $PWD/out:/tmp/demo osrr/hongbiaoz__dsv_planner:demo`

<!-- osrr-prebuilt-image -->
- Prebuilt image (instead of building): the fork's GitHub Actions workflow (`.github/workflows/osrr-docker.yml`)
  builds this Dockerfile on every push to `osrr-replication` and publishes it as a public package (linux/amd64):
  `docker pull ghcr.io/opensourceroboticsrepos/hongbiaoz__dsv_planner:demo`
  `docker tag ghcr.io/opensourceroboticsrepos/hongbiaoz__dsv_planner:demo osrr/hongbiaoz__dsv_planner:demo`
  then use the same `docker run` command as above. The demo itself still runs locally (data/GPU as noted above).
