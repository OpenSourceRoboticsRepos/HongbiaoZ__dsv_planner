#!/bin/bash
# Headless DSVP exploration in the CMU development environment (gzserver only, no RViz).
set -u
WORLD=${WORLD:-garage}; TIMEOUT=${TIMEOUT:-3600}
DOM=${ROS_DOMAIN_ID:-0}
export ROS_MASTER_URI=http://localhost:$((11300 + DOM))
export GAZEBO_MASTER_URI=http://localhost:$((11345 + DOM))
export TIMEOUT
mkdir -p /tmp/demo; rm -f /tmp/demo/status /tmp/demo/stop /tmp/demo/finished
source /dsvp_ws/devel/setup.bash
export ROS_LOG_DIR=/tmp/demo/roslog
echo "[demo] DSVP world=$WORLD timeout=${TIMEOUT}s ROS_MASTER_URI=$ROS_MASTER_URI GAZEBO_MASTER_URI=$GAZEBO_MASTER_URI"

roscore -p $((11300 + DOM)) > /tmp/demo/roscore.log 2>&1 &
for i in $(seq 60); do rostopic list >/dev/null 2>&1 && break; sleep 1; done
CONN=true; [ "$WORLD" = indoor ] && CONN=false
# development environment, headless (same launch file as the ICRA 2022 replication: no joystick, RViz or camera sensor)
roslaunch --wait /ws/docker/system_headless.launch world_name:=$WORLD checkTerrainConn:=$CONN > /tmp/demo/system.log 2>&1 &
for i in $(seq 180); do
  rostopic echo -n 1 /registered_scan/header/seq >/dev/null 2>&1 && break; sleep 1
done
rostopic echo -n 1 /registered_scan/header/seq >/dev/null 2>&1 || { echo "[demo] no lidar scan; tail of system.log:"; tail -30 /tmp/demo/system.log; echo "[demo] RESULT: FAIL"; exit 1; }
echo "[demo] simulation stack up (gzserver, vehicleSimulator, localPlanner, terrainAnalysis, visualizationTools)"

python3 /dsvp_ws/docker/metrics.py &
MPID=$!
roslaunch /dsvp_ws/docker/dsvp_headless.launch world_name:=$WORLD > /tmp/demo/planner.log 2>&1 &
PPID2=$!
START=$(date +%s)
while kill -0 $MPID 2>/dev/null; do
  grep -q "Exploration completed" /tmp/demo/planner.log && touch /tmp/demo/finished
  if ! kill -0 $PPID2 2>/dev/null; then echo "[demo] planner launch exited"; touch /tmp/demo/stop; fi
  sleep 2
done
WALL=$(( $(date +%s) - START ))
STATUS=$(cat /tmp/demo/status 2>/dev/null || echo unknown)
grep -c "Planning iteration" /tmp/demo/planner.log | sed 's/^/[dsvp] planning iterations: /'
grep -aE "process has died|Segmentation|terminate called" /tmp/demo/planner.log | head -3 | sed 's/^/[dsvp] /'
echo "[demo] wall time ${WALL}s, status: $STATUS, host load: $(cut -d' ' -f1-3 /proc/loadavg)"
pkill -INT -f roslaunch; sleep 5; pkill -9 -f gzserver; pkill -f roscore
if [ "$STATUS" = finished ]; then echo "[demo] RESULT: PASS (DSVP explored $WORLD and reported completion)"
elif [ "$STATUS" = timeout ] || [ "$STATUS" = stalled ]; then echo "[demo] RESULT: PARTIAL ($STATUS before completion)"
else echo "[demo] RESULT: FAIL"; fi
