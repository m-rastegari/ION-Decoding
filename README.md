# ION-Decoding

ION-Decoding is an interactive, unsupervised and offline spike sorting
program for single-channel extracellular recordings, written in MATLAB. The
spikes are detected and aligned, ordered with the OPTICS algorithm, and the
cluster agents are suggested from the reachability plot. The suggested
clusters can be used directly, or the cluster agents can be selected and
edited by the user before the classification.

![Main window](docs/figures/main_window.png)

## Contents

- [Algorithm](#algorithm)
- [Requirements](#requirements)
- [Installation](#installation)
- [Quick start with the sample data](#quick-start-with-the-sample-data)
- [Using your own data](#using-your-own-data)
- [Using the interface](#using-the-interface)
- [Command line use](#command-line-use)
- [Datasets](#datasets)
- [Evaluation with a ground truth](#evaluation-with-a-ground-truth)
- [Troubleshooting](#troubleshooting)
- [Repository structure](#repository-structure)
- [Third-party code](#third-party-code)
- [Citation](#citation)

## Algorithm

![Block diagram](docs/figures/block_diagram.png)

1. Signal conditioning: band-pass Butterworth filter (2nd order,
   300-6000 Hz) applied forward and backward.
2. Spike detection: amplitude threshold at 4 times the noise level, where the
   noise level is estimated as `median(|x|) / 0.6745`. Only the largest peak
   in each 1 ms window is kept.
3. Feature extraction: the spikes are segmented and aligned with the
   high-resolution alignment method of EMGlab, and the aligned time samples
   are used as features.
4. OPTICS clustering: the spikes are ordered with OPTICS (50 neighbours). In
   the reachability plot the clusters appear as valleys, and the local minima
   of the plot are the suggested cluster agents (SCAs).
5. Cluster merging: two neighbouring agents are merged if their waveforms are
   correlated (r >= 0.8) and putting their spikes together does not make
   more refractory period (2 ms) violations, or if they are close to each
   other in the ordering with no peak of the reachability plot between them.
6. Classification: each spike is assigned to the nearest cluster agent
   (minimum Euclidean distance) if its correlation with that agent is at
   least 0.8. The other spikes are left in cluster 0.
7. Firing rates: the firing rate of each neuron is the inverse of the 10%
   trimmed mean of its inter-spike intervals.

## Requirements

- MATLAB R2019b or newer (tested with R2024b)
- Signal Processing Toolbox
- Statistics and Machine Learning Toolbox

To check which toolboxes are installed, type `ver` in the MATLAB Command
Window. Missing toolboxes can be installed from the **Home** tab, **Add-Ons**,
**Get Add-Ons**.

The interface was made with GUIDE. GUIDE apps still run in the new MATLAB
releases, but from R2025a the layout of the window (`IONDecoding.fig`) cannot
be edited in GUIDE anymore. The code can be edited as usual.

## Installation

1. Download the program. On the GitHub page of this repository click the
   green **Code** button and choose **Download ZIP**, then unzip the file.
   Alternatively, if you use git, clone the repository:

   ```
   git clone https://github.com/m-rastegari/ION-Decoding.git
   ```

2. Open MATLAB.
3. Go to the folder of the program (the folder that contains
   `IONDecoding.m`). You can do this with the **Current Folder** browser, or
   by typing for example

   ```matlab
   cd('C:\Programs\ION-Decoding')
   ```

4. Start the program:

   ```matlab
   IONDecoding
   ```

   The program adds the folders it needs to the MATLAB path by itself, so no
   other installation step is needed. The bundled EMGlab does not need to be
   installed separately either.

5. (Optional) To start ION-Decoding from any folder in the future, add it to
   the path permanently while you are in its folder:

   ```matlab
   addpath(pwd)
   ion_setup
   savepath
   ```

   If `savepath` reports that the path cannot be saved, select **Set Path**
   from the **Home** tab and click **Save**.

## Quick start with the sample data

The folder `sample_data` contains a short synthetic recording with three
neurons, so the program can be tried right after the installation.

1. Start the program with `IONDecoding`.
2. Click **Load Data** and select `sample_data/sample_recording.mat`. The
   filtered data, the reachability plot and the detected spikes are shown.
   The red stars on the reachability plot are the suggested cluster agents.
3. Tick **Continue with SCAs results**. The spikes are classified and the
   clusters are shown on the right side of the window. The number of
   detected neurons should be 3.
4. Click **Detailed Plots** to see the waveforms and inter-spike interval
   histograms of the clusters.
5. Click the save button in the toolbar to save the results.

## Using your own data

The recording must be saved in a MAT-file, in a vector named `data`. The
sampling rate is read from one of these variables if the file has it:

| Variable           | Unit |
|--------------------|------|
| `fs`, `Fs` or `sr` | Hz   |
| `samplingInterval` | ms   |

If the file has none of them, 24 kHz is used. Because the upper edge of the
filter is 6 kHz, the sampling rate must be higher than 12 kHz.

For example, a recording in a variable `x` sampled at 30 kHz can be saved
with

```matlab
data = x;
fs = 30000;
save('my_recording.mat', 'data', 'fs');
```

## Using the interface

1. **Load Data** reads the recording and sorts it. To sort only the first
   part of a long recording, write the duration in seconds in the box next
   to **Apply** and press **Apply**. Writing 0 sorts the whole recording
   again.
2. Choose the cluster agents in one of these two ways:
   - Tick **Continue with SCAs results** to use the suggested cluster agents.
   - Or select the agents yourself. Click on the reachability plot, or use
     **Add SCA** to go through the suggested agents one by one, and press
     **Plot Cluster Agent** to add the agent to the list. The spikes of the
     selected agents are shown under **Figures**. **Edit** makes the list
     editable (set an agent to 0 to remove it) and **Apply** applies the
     changes. At the end press **Classification**.
3. The clusters are shown in the Clusters panel. If there are more than
   three clusters, all of them are also shown in a separate window. The
   buttons above the spike plot show all the detected spikes (`<`), the
   classified spikes (`-`) or the cluster agents (`>`). **Detailed Plots**
   shows the spikes and the inter-spike interval histogram of each cluster.
4. The save button in the toolbar saves the results in a MAT-file:

| Variable      | Description                                         |
|---------------|-----------------------------------------------------|
| `FR`          | firing rate of each cluster (Hz)                    |
| `spike_times` | time of each detected spike (s)                     |
| `labels`      | cluster of each spike (0 = unclassified)            |
| `agents`      | cluster agents, as positions in the OPTICS ordering |
| `fs`          | sampling rate (Hz)                                  |
| `data_file`   | name of the sorted recording                        |

![Detailed plots](docs/figures/detailed_plots.png)

## Command line use

The algorithm can also be used without the interface:

```matlab
ion_setup
s = load('sample_data/sample_recording.mat');
result = sort_spikes(s.data, s.fs);

rd = result.RD(result.order);
plot(rd), hold on
plot(result.agents, rd(result.agents), 'r*')
```

`help sort_spikes` lists the parameters and the outputs.
[`examples/sort_recording.m`](examples/sort_recording.m) is a complete
example that sorts a recording and compares the result with its ground
truth.

## Datasets

- **Sample recording.** `sample_data/sample_recording.mat` is a 30 s
  synthetic recording (24 kHz) with three neurons firing at about 8, 12 and
  5 Hz. It contains `data`, `fs` and the ground truth `ground_truth` as a
  `[time label]` matrix. It was made with
  `examples/make_synthetic_recording.m`.

- **Simulations of Pedreira et al. (2012).** ION-Decoding was evaluated on
  the 95 simulated recordings of this study. Each simulation is 10 minutes
  long, sampled at 24 kHz, and contains 2 to 20 single units together with
  multi-unit activity. The spike shapes come from recordings of the monkey
  basal ganglia and neocortex. The dataset was made by the group of
  R. Quian Quiroga at the University of Leicester and is not included in
  this repository. Please refer to the article for the data:

  > C. Pedreira, J. Martinez, M. J. Ison, R. Quian Quiroga. How many neurons
  > can we see with current spike sorting algorithms? Journal of Neuroscience
  > Methods 211 (2012) 58-65. https://doi.org/10.1016/j.jneumeth.2012.07.010

  In this dataset `simulation_N.mat` contains the recording in the variable
  `data`, which can be loaded directly in ION-Decoding. `ground_truth.mat`
  contains three cell arrays, where row N belongs to simulation N:

  | Variable                | Description                                          |
  |-------------------------|------------------------------------------------------|
  | `su_waveforms{N}`       | waveform of each single unit (316 samples at 96 kHz) |
  | `spike_classes{N}`      | class of each spike (0 = multi-unit activity)        |
  | `spike_first_sample{N}` | first sample of each spike in the recording          |

- **Other simulated datasets.** The simulated recordings of Quiroga et al.
  (2004), available from the
  [University of Leicester](https://figshare.le.ac.uk/articles/dataset/Simulated_dataset/11897595),
  contain the signal in `data` and the sampling interval in
  `samplingInterval`, so they can also be loaded directly.

## Evaluation with a ground truth

The functions in [`evaluation`](evaluation) compare a sorting result with a
ground truth. Both are given as `[time label]` matrices, with the times in
seconds.

- `compare_firing_patterns` finds the matching units of the two results.
- `agreement_rate` gives the accuracy and the firing rates of each matched
  pair of units.

For a simulation of Pedreira et al. the ground truth can be made like this:

```matlab
gt = load('ground_truth.mat');
n = 1;   % simulation number
gold = [double(gt.spike_first_sample{n}(:)) / 24000, double(gt.spike_classes{n}(:))];
```

See [`examples/sort_recording.m`](examples/sort_recording.m) for a complete
example. The tests of the program can be run with

```matlab
results = runtests('tests')
```

## Troubleshooting

- `Undefined function 'butter'` or `'filtfilt'`: the Signal Processing
  Toolbox is not installed.
- `Undefined function 'trimmean'`: the Statistics and Machine Learning
  Toolbox is not installed.
- `Only N spikes were detected`: the recording is too short or the spikes
  are smaller than the detection threshold. At least 51 spikes are needed.
- The data file is not accepted: check that the signal is saved in a
  variable named `data`.
- The window does not fit on the screen: the window can be resized and
  maximized like any other MATLAB figure.

## Repository structure

```
IONDecoding.m, .fig      graphical interface
sort_spikes.m            ION-Decoding algorithm
optics.m                 OPTICS ordering
classify_spikes.m        classification with the cluster agents
firing_rates.m           firing rates
ion_setup.m              adds the needed folders to the path
evaluation/              comparison with a ground truth
examples/                command line example and synthetic data
sample_data/             sample recording
tests/                   tests
emglab1.03/              EMGlab 1.03
docs/figures/            figures of this file
```

## Third-party code

- **EMGlab 1.03**, Copyright (c) 2006-2009 Kevin C. McGill and others,
  licensed under the Aladdin Free Public License (see
  [`emglab1.03/license.txt`](emglab1.03/license.txt)). ION-Decoding uses its
  routines for spike detection, segmentation and high-resolution alignment.
  Changes to the original EMGlab:
  - `m files/findpeaks.m` was renamed to `findpeaks_of_EMG.m` because of a
    name clash with the Signal Processing Toolbox, and `m files/autodetect.m`
    was changed accordingly.
  - `evaluation/compare_firing_patterns.m` is based on the comparison of
    annotations in `m files/emgcompare.m`.
  - The line endings were converted to LF, and the preferences file
    (`emglab.prefs`) and an editor backup file were removed.
- **OPTICS**, based on the implementation of M. Daszykowski (University of
  Silesia, 2004).

## Citation

If you use ION-Decoding in your research, please cite:

> M. Rastegari, H. R. Marateb. ION-Decoding: A Single-channel Interactive
> Offline Neural Decoding Algorithm for a large number of neurons. bioRxiv
> (2020). https://doi.org/10.1101/2020.11.16.385583

```bibtex
@article{rastegari2020iondecoding,
  title   = {{ION-Decoding}: A Single-channel Interactive Offline Neural Decoding Algorithm for a large number of neurons},
  author  = {Rastegari, Mohsen and Marateb, Hamid Reza},
  journal = {bioRxiv},
  year    = {2020},
  doi     = {10.1101/2020.11.16.385583},
  url     = {https://www.biorxiv.org/content/10.1101/2020.11.16.385583v1}
}
```
