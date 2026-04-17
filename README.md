# vvtk_slurm — BIFI Agustina

Simplified SLURM job submission wrappers for the [BIFI Agustina](https://doc-publica.bifi.es/agustina/manual_agustina.html) cluster.

Inspired by [vvtk_condor](https://github.com/amiguelartiaga/vvtk_condor).

## Quick Install

```bash
curl -fsSL http://dihana.cps.unizar.es/~cadrete/slurm_bifi | bash
```

Or download and run locally:

```bash
bash slurm_bifi
```

The installer will:

1. Ask for an install directory (default: `~/.local/bin`)
2. Extract all scripts there
3. Offer to add the directory to your `PATH` in `~/.bashrc`

Pressing Enter on every prompt accepts the defaults and gives you a working
setup.

### Manual install (alternative)

```bash
# Clone and add to PATH
git clone <repo_url> && chmod +x vvtk_slurm/src/bifi/*
export PATH="$PATH:$(pwd)/vvtk_slurm/src/bifi"
```

### Rebuild the installer after changes

```bash
bash build_installer.sh    # produces slurm_bifi
```

## Cluster Reference

| Partition | CPUs | RAM | GPUs | Nodes |
|---|---|---|---|---|
| `rasmia_hopper` | 2×Intel Xeon Platinum 8462Y+ (64 cores) | 1.5 TB | 4×NVIDIA H100 | 3 |
| `rasmia_ada` | 2×Intel Xeon Gold 6548Y+ (64 cores) | 2 TB | 4×NVIDIA L40s | 9 |
| `agustina_thin` | 2×AMD EPYC 7763 (64 cores) | 256 GB | — | 93 |
| `agustina_fat` | 2×AMD EPYC 7763 (64 cores) | 512 GB | — | 3 |

All partitions have a **7-day** maximum wall-clock time.
The wrappers currently generate a minimal `sbatch` header and do not set
`--account`, `--mem`, or `--time`.

## Usage

```bash
slurm my_script.sh                        # H100 GPU job, blocking (default)
slurm --noblock my_script.sh arg1 arg2    # GPU job, non-blocking
slurm --nogpu my_script.sh                # CPU-only job
slurm --ada my_script.sh                  # L40s GPU job
slurm --cpus 4 my_script.sh               # 4 tasks per node
slurm --nice my_script.sh                 # Lower priority
slurm --help                              # Show all options
```

### Options

| Flag | Effect | Default |
|---|---|---|
| `--nogpu` | CPU-only on `agustina_thin` (alias: `--cpu`) | GPU on |
| `--ada` | Use L40s GPUs (`rasmia_ada`) | H100 (`rasmia_hopper`) |
| `--cpus N` | Tasks per node | 1 |
| `--nice` | Lower priority | off |
| `--noblock` | Return immediately | block |
| `--node NAME` | Pin to a specific node | any |

### One-liner wrappers

| Command | Equivalent |
|---|---|
| `slurm_cpu` | `slurm --nogpu` |
| `slurm_ada` | `slurm --ada` |
| `slurm_nice` | `slurm --nice` |

### Loop & monitor tools

- `slurm_for` — submit an array of indexed jobs
- `slurm_list` — submit jobs from a list file
- `slurm_joblist` — show running jobs grouped by node

## Tutorial

### 1. Submit a single CPU job with `slurm`

This is the style currently generated for a CPU job:

```bash
#!/bin/env bash

#SBATCH -J helloTest
#SBATCH -o helloTest.o%j
#SBATCH -N 1
#SBATCH --ntasks-per-node=1
#SBATCH -p agustina_thin

echo "Hello world, I am running on node $HOSTNAME"
sleep 10
date
```

You can submit the equivalent command with:

```bash
slurm --nogpu bash helloTest.sh
```

### 2. Submit a single GPU job with `slurm`

This is the style currently generated for a GPU job:

```bash
#!/bin/env bash

#SBATCH -J helloTest
#SBATCH -o helloTest.o%j
#SBATCH -N 1
#SBATCH --ntasks-per-node=1
#SBATCH -p rasmia_hopper

echo "Hello world, I am running on node $HOSTNAME"
nvidia-smi
sleep 10
date
```

You can submit the equivalent command with:

```bash
slurm bash helloGpu.sh
```

For a quick GPU check, create a small Python script that uses the GPU:

```bash
echo 'import torch
x = torch.randn(5).to("cuda")
print(x)' > gpu_test.py
```

Submit it (blocks until done):

```bash
slurm python gpu_test.py
```

Check the output:

```bash
cat .slurm/python_gpu_test.py.log
```

Check job status in another terminal:

```bash
slurm_joblist --me
```

### 3. Submit an array of jobs with `slurm_for`

Create a script that receives a job index as its last argument:

```bash
echo 'import sys
i = int(sys.argv[1])
print(f"entering job {i+1}")' > job.py
```

Submit 5 indexed jobs (each receives 0..4 as its last argument):

```bash
slurm_for --cpu python job.py 5
```

Check individual outputs:

```bash
cat .slurm/python_job.py_5_000.log   # output of job 1
cat .slurm/python_job.py_5_001.log   # output of job 2
```

### 4. Submit jobs from a list with `slurm_list`

Create a list of files to process:

```bash
echo 'file1
file2
file3' > filelist.txt
```

Create a script that processes each file:

```bash
echo 'import sys
f = sys.argv[1]
print(f"processing {f}")' > process.py
```

Submit one job per line:

```bash
slurm_list --cpu python process.py filelist.txt
```

Check individual outputs:

```bash
cat .slurm/python_process.py_filelist.txt_000.log   # output for file1
cat .slurm/python_process.py_filelist.txt_001.log   # output for file2
cat .slurm/python_process.py_filelist.txt_002.log   # output for file3
```

### 5. Monitor running jobs

```bash
slurm_joblist          # all users' jobs grouped by node
slurm_joblist --me     # only your jobs
```

### 6. Cancel a job

Use standard SLURM commands:

```bash
scancel <job_id>
```

## Log Files

All logs and generated SLURM scripts are stored in `.slurm/` under the
current working directory:

- `.slurm/<tag>.log` — stdout
- `.slurm/<tag>.err` — stderr
- `.slurm/<tag>.sh` — generated SLURM script
- `.slurm/<tag>.lock` — lock file (removed when job completes)
