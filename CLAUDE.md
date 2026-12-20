# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

OAISYS (Outdoor Artificial Intelligent SYstems Simulator, IROS 2021, "A Photorealistic Terrain Simulation Pipeline for Unstructured Outdoor Environments") is a Blender-based generator of procedural (planetary) outdoor scenes. It renders RGB, pinhole depth and multi-level semantic plus instance annotations. Everything is driven by one JSON config (`cfgExamples/OAISYS_default_cfg.json`). There is no training code.

## Run

```bash
python run_oaisys.py --blender-install-path ~/blender [--config-file cfg.json]
# downloads Blender 3.6.21 LTS (pinned in run_oaisys.py; README still says 2.93), then runs:
blender --background --python-use-system-env --python-exit-code 2 \
        --python terrain_stage_simulator_2_cmdline.py -- -c cfg.json     # cwd + PYTHONPATH = repo root
```
Output goes to `SIMULATION_SETUP.outputPath` (default `oaisys_tmp/`): `<date>/batch_000N/sensor_1/<id>sensor_1_{rgb_00.png, pinhole_depth_00.exr, semantic_label_00.png, semantic_label_01.png, instance_label_00.png}` plus `cfg/initial_cfg.json`.

Post-processing (system Python: numpy<1.24, opencv, scikit-image, yacs, h5py, pyyaml):
`cd post_processing && python3 apply_post_processing.py --config-file X.yaml FORMAT hdf5|coco BASE_PATH <run dir>`.

## Architecture

- `terrain_stage_simulator_2_cmdline.py` -> `src/TSS_simulation.py` (`TSS_OP_CStageSimulator.execute`): loads the cfg, builds the handles, then loops batches x samples.
- Handles in `src/handle/` (render, sensor, environment effects, render post-processing) and `src/assets/handle/` (stages, materials, meshes). Each one loads modules by the `type` string in the cfg (e.g. `StageBlenderLandscape` uses Blender's A.N.T. landscape add-on, `MaterialTerrain` mixes PBR textures from `oaisys_data/examples/assets/materials`, `MeshMultipleRandom` scatters rocks as particles from `oaisys_data/blender_files/rocks`).
- Render passes `src/rendering/passes/{RGBDPass,SemanticPass,InstancePass}.py`: each pass switches materials to label colors and renders through compositor File Output nodes. `renderDevice` GPU means CUDA. CPU works too.
- Label encoding: IDs are written as RGB colors with 51 labels per channel (step 5). Decode with `post_processing/io_utils.PostprocessUtils.denoise_label(img_bgr, {"num_classes":51})` = ch0/5 + ch1/5*51 + ch2/5*51^2 (cv2 BGR channel order). Default cfg: level 1 terrain 30 / rocks 60 / sky 500, level 2 terrain 500 / rocks 200 / sky 500. Instance 0 = background.

## Docker

- `Dockerfile` (ubuntu:22.04 + official Blender 3.6.21 tarball + post-processing deps). Image `osrr/dlr-rm__oaisys:demo`.
- `docker/run_demo.sh` (default CMD): `docker/make_demo_cfg.py` derives a small CPU config from the default cfg (320x240 with K scaled, 16 spp, 2 batches x 2 samples, env `DEMO_*`). It runs Blender with `-t ${DEMO_THREADS:-3}`, then `docker/check_outputs.py` (label classes, sky/infinite-depth consistency, depth range, instances lying on rocks). After that it runs the repo's HDF5 post-processing with `docker/pp_hdf5.yaml` and prints `[demo] RESULT: PASS|FAIL`.
- `docker run --rm --name osrr_oaisys -v $PWD/out:/out osrr/dlr-rm__oaisys:demo`

<!-- osrr-prebuilt-image -->
- Prebuilt image (instead of building): the fork's GitHub Actions workflow (`.github/workflows/osrr-docker.yml`)
  builds this Dockerfile on every push to `osrr-replication` and publishes it as a public package (linux/amd64):
  `docker pull ghcr.io/opensourceroboticsrepos/dlr-rm__oaisys:demo`
  `docker tag ghcr.io/opensourceroboticsrepos/dlr-rm__oaisys:demo osrr/dlr-rm__oaisys:demo`
  then use the same `docker run` command as above. The demo itself still runs locally (data/GPU as noted above).
