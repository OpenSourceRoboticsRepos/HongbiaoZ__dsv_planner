# DSVP: Dual-Stage Viewpoint Planner (IROS 2021) -- headless exploration demo, CPU only, ROS 1 Noetic.
#
# DSVP runs inside the CMU Autonomous Exploration Development Environment. This image is layered on the
# replication image of that environment (ICRA 2022 replication, built from
# https://github.com/HongbiaoZ/autonomous_exploration_development_environment noetic @ bf0cba7 with its own
# Dockerfile; it contains /ws with vehicle_simulator, local_planner, terrain_analysis, visualization_tools and the
# garage + indoor models). The default BASE is that image as published on GHCR by the environment's fork;
# to use a local build instead, pass --build-arg BASE=osrr/hongbiaoz__autonomous_exploration_development_environment:demo.
#
# Build (host network: Google Drive download of the environment models for 'campus'):
#   docker build --network=host --progress=plain -t osrr/hongbiaoz__dsv_planner:demo .
# Run (default: DSVP explores 'garage' until it reports "Exploration completed"; prints explored volume /
# traveling distance over time and "[demo] RESULT: ..."):
#   docker run --rm --cpus=3 --name osrr_dsvp -e ROS_DOMAIN_ID=278 osrr/hongbiaoz__dsv_planner:demo
# Options (environment variables):
#   WORLD=garage|indoor|campus   environment (paper: indoor, campus, garage)
#   TIMEOUT=3600                 max simulated seconds since the vehicle started moving
#   PRINT_EVERY=60               progress print period (sim s)
#   ROS_DOMAIN_ID=N              ROS master on port 11300+N, Gazebo master on 11345+N
#   -v $PWD/out:/tmp/demo        keep logs, metrics/trajectory files and curve.csv
ARG BASE=ghcr.io/opensourceroboticsrepos/hongbiaoz__autonomous_exploration_development_environment:demo
FROM ${BASE}

# snapshots.ros.org (the apt source of this EOL ROS base image) answers 403 Forbidden since
# Dec 2026: drop it and use packages.ros.org with the current ROS signing key.
RUN for f in $(grep -rl 'snapshots.ros.org' /etc/apt/sources.list.d/ || true); do rm -f "$f"; done \
    && apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends curl ca-certificates \
    && curl -fsSL https://raw.githubusercontent.com/ros/rosdistro/master/ros.key \
       -o /usr/share/keyrings/ros-archive-keyring.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/ros-archive-keyring.gpg] http://packages.ros.org/ros/ubuntu focal main" \
       > /etc/apt/sources.list.d/ros-latest.list \
    && rm -rf /var/lib/apt/lists/*

SHELL ["/bin/bash", "-c"]
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      ros-noetic-octomap-ros ros-noetic-octomap-msgs libgoogle-glog-dev libgflags-dev \
    && rm -rf /var/lib/apt/lists/*

# Extra environment models (same Google Drive file as the development environment's download script)
ARG ENVS="campus"
RUN cd /tmp && curl -sSL -o env.zip \
      "https://drive.usercontent.google.com/download?id=1V4MWCD3qYLr3RFLLATbqAh_lXKcCU39C&confirm=t" \
    && cd /ws/src/vehicle_simulator/mesh && for e in ${ENVS}; do unzip -q -o /tmp/env.zip "$e/*"; done \
    && rm /tmp/env.zip && ls /ws/src/vehicle_simulator/mesh

# DSVP workspace, overlaid on the development environment workspace
COPY src /dsvp_ws/src
RUN rm -rf /dsvp_ws/src/catkin_simple/test \
    && source /ws/devel/setup.bash && cd /dsvp_ws \
    && catkin_make -j3 -DCMAKE_BUILD_TYPE=Release 2>&1 | tail -n 30 \
    && test -x devel/lib/dsvplanner/dsvplanner && test -x devel/lib/dsvp_launch/exploration \
    && test -x devel/lib/graph_planner/graph_planner

COPY docker /dsvp_ws/docker
RUN chmod +x /dsvp_ws/docker/*.sh /dsvp_ws/docker/*.py
WORKDIR /dsvp_ws
ENTRYPOINT ["/dsvp_ws/docker/run_dsvp.sh"]
