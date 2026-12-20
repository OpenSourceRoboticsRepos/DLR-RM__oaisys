# OAISYS (IROS 2021) - headless, CPU-only replication image.
#
# Blender 3.6.21 LTS (the version pinned in run_oaisys.py; README still says 2.93)
# is installed from the official tarball. The demo renders a few procedurally
# generated planetary terrain scenes with Cycles on the CPU (small resolution,
# low sample count) and checks the annotation outputs (RGB, pinhole depth EXR,
# 2 semantic levels, instance), then runs the repo's HDF5 post-processing.
#
# Build:
#   docker build --progress=plain -t osrr/dlr-rm__oaisys:demo .
# Run demo (prints "[demo] RESULT: PASS|FAIL"):
#   docker run --rm --name osrr_oaisys osrr/dlr-rm__oaisys:demo
# Options (env): DEMO_THREADS=3 DEMO_BATCHES=2 DEMO_SAMPLES_PER_BATCH=2
#   DEMO_RES=320x240 DEMO_SPP=16 ; mount -v $PWD/out:/out to keep the renders.
# Full upstream run (default cfg, 640x480, 128 spp, GPU->CPU):
#   docker run --rm osrr/dlr-rm__oaisys:demo python3 run_oaisys.py --blender-install-path /opt/blender
FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl xz-utils python3 python3-pip \
      libx11-6 libxi6 libxxf86vm1 libxfixes3 libxrender1 libxkbcommon0 \
      libsm6 libice6 libgl1 libegl1 libglu1-mesa libxext6 \
    && rm -rf /var/lib/apt/lists/*

# Official Blender release archive. download.blender.org answers 403 to GitHub Actions runners (seen
# 2026-12-20; it works from other hosts), so fall back to an official Blender mirror; the archive is
# checked against the SHA-256 published in download.blender.org/release/Blender3.6/blender-3.6.21.sha256.
ARG BLENDER_VERSION=3.6.21
ARG BLENDER_SHA256=89a02947f67ef640a5f587ea6a865fafb66c9db5c546223926514e186124bf54
RUN mkdir -p /opt/blender && cd /tmp && F=blender-${BLENDER_VERSION}-linux-x64.tar.xz \
 && for m in https://download.blender.org https://mirrors.ocf.berkeley.edu/blender https://ftp.nluug.nl/pub/graphics/blender; do \
      curl -fsSL -o $F $m/release/Blender3.6/$F && break; done \
 && echo "${BLENDER_SHA256}  $F" | sha256sum -c - \
 && tar -xJf $F -C /opt/blender && rm -f $F \
 && ln -s /opt/blender/blender-${BLENDER_VERSION}-linux-x64/blender /usr/local/bin/blender

# deps for post_processing/ and for the output checker (system python, not Blender's)
RUN pip3 install --no-cache-dir numpy==1.23.5 opencv-python-headless==4.8.1.78 pillow \
      scikit-image==0.21.0 yacs h5py pyyaml

ENV OPENCV_IO_ENABLE_OPENEXR=1
WORKDIR /oaisys
COPY . /oaisys
RUN chmod +x docker/run_demo.sh
CMD ["/oaisys/docker/run_demo.sh"]
