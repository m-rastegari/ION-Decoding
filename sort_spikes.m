function result = sort_spikes(data, fs, opts)
%SORT_SPIKES Sort the spikes of an extracellular recording with ION-Decoding.
%   RESULT = SORT_SPIKES(DATA) sorts the single-channel recording DATA,
%   sampled at 24 kHz.
%
%   RESULT = SORT_SPIKES(DATA, FS) uses the sampling frequency FS in Hz.
%
%   RESULT = SORT_SPIKES(..., Name, Value) changes the default parameters:
%
%       'Band'              Band-pass filter edges (Hz)          [300 6000]
%       'ThresholdSD'       Detection threshold, in robust noise SDs     4
%       'SpikeWidth'        Length of the spike window (s)            1e-3
%       'MinPoints'         OPTICS neighbourhood size                   50
%       'MinCorr'           Minimum correlation with a cluster agent   0.8
%       'RefractoryPeriod'  Refractory period used for merging (s)    2e-3
%
%   The recording is band-pass filtered and spikes are detected with an
%   amplitude threshold. Spikes are segmented and aligned with the
%   high-resolution method of EMGlab, ordered with OPTICS, and the local
%   minima of the reachability plot are taken as suggested cluster agents
%   (SCAs). Neighbouring agents that belong to the same unit are merged and
%   every spike is assigned to its nearest agent.
%
%   RESULT is a struct with the fields
%
%       filtered     filtered recording (row vector)
%       time         time of each sample of FILTERED (s)
%       threshold    detection threshold
%       spikes       aligned spike waveforms, one spike per column
%       spike_times  spike times (s), column vector
%       RD, CD       OPTICS reachability and core distances
%       order        OPTICS ordering of the spikes
%       agents       suggested cluster agents, as positions in ORDER
%       labels       cluster of each spike (0 = unclassified)
%
%   Example:
%       s = load('simulation_1.mat');
%       result = sort_spikes(s.data, 24000);
%       plot(result.RD(result.order))
%
%   See also CLASSIFY_SPIKES, OPTICS, ION_SETUP.

arguments
    data {mustBeNumeric, mustBeReal}
    fs (1,1) double {mustBePositive} = 24000
    opts.Band (1,2) double {mustBePositive} = [300 6000]
    opts.ThresholdSD (1,1) double {mustBePositive} = 4
    opts.SpikeWidth (1,1) double {mustBePositive} = 1e-3
    opts.MinPoints (1,1) double {mustBeInteger, mustBePositive} = 50
    opts.MinCorr (1,1) double = 0.8
    opts.RefractoryPeriod (1,1) double {mustBeNonnegative} = 2e-3
end

if opts.Band(2) >= fs/2
    error('sort_spikes:band', ...
        'The upper filter edge (%g Hz) must be below the Nyquist frequency (%g Hz).', ...
        opts.Band(2), fs/2);
end
% EMGlab routines are needed for detection and alignment
if exist('sigseg', 'file') ~= 2
    ion_setup();
end

data = double(data(:)).';   % the EMGlab routines expect a row vector
dt = 1/fs;

% band-pass filtering (300-6000 Hz by default)
[b, a] = butter(2, opts.Band / (fs/2));
x = filtfilt(b, a, data); % filtered data

% threshold detection, noise level estimated from the median of |x|
threshold = opts.ThresholdSD * median(abs(x)) / 0.6745;
sig = struct('sig', x, 't0', 0, 'dt', dt);
width = goodwidth(opts.SpikeWidth, dt);

% active segment detection, only the largest peak in each window is kept
times = findpeaks_of_EMG(sig, threshold, width);

if numel(times) <= opts.MinPoints
    error('sort_spikes:tooFewSpikes', ...
        'Only %d spikes were detected; at least %d are needed.', ...
        numel(times), opts.MinPoints + 1);
end

% segmentation and high resolution alignment
[~, segments] = sigseg(sig, times, width, 'c');
[segments, offset] = hr_align(segments);
spikes = irtp(segments);
spike_times = times(:) - offset(:) * dt;   % corrected spike times

% OPTICS ordering of the aligned spikes
[RD, CD, order] = optics(spikes', opts.MinPoints);

% suggested cluster agents (SCAs) are the local minima of the reachability plot
agents = find(islocalmin(RD(order)));

% doing classification
labels = classify_spikes(spikes, spikes(:, order(agents)), opts.MinCorr);

% cluster merging, the spikes are classified again if any agent was merged
merged = merge_agents(agents, labels, spikes, spike_times, RD, order, opts);
if numel(merged) ~= numel(agents)
    agents = merged;
    labels = classify_spikes(spikes, spikes(:, order(agents)), opts.MinCorr);
end

result = struct( ...
    'filtered', x, ...
    'time', (0:numel(x) - 1) * dt, ...
    'threshold', threshold, ...
    'spikes', spikes, ...
    'spike_times', spike_times, ...
    'RD', RD, ...
    'CD', CD, ...
    'order', order, ...
    'agents', agents, ...
    'labels', labels);
end

function merged = merge_agents(agents, labels, spikes, spike_times, RD, order, opts)
% Cluster merging. Two neighbouring agents in the reachability plot are
% merged if
%   - their waveforms are correlated and putting their spikes together does
%     not make more refractory period violations, or
%   - they are less than 150 samples apart in the ordering and there is no
%     peak of the reachability plot between them.
% From two merged agents, the one with the lower RD is kept.

n_agents = numel(agents);
if n_agents < 2
    merged = agents;
    return
end

% spike times and number of refractory period violations of each cluster
classified = labels(labels ~= 0);
times = cell(1, n_agents);
violations = zeros(1, n_agents);
for i = 1:n_agents
    times{i} = spike_times(find(classified == i)); %#ok<FNDSB>
    violations(i) = sum(diff(sort(times{i})) <= opts.RefractoryPeriod);
end

% peaks of the reachability plot, which separate the clusters
[~, peaks] = findpeaks(RD(order), 'MinPeakDistance', 100, 'Threshold', 1e-5);
peaks = peaks(1:end-1);

merged = zeros(1, 0);
f = 1;
did_merge = false;
k = 1;
while k < n_agents
    a1 = agents(k);
    a2 = agents(k + 1);

    % violations if the two clusters are put together
    pooled = sort([times{k}; times{k + 1}]);
    pooled_violations = sum(diff(pooled) <= opts.RefractoryPeriod);
    % similarity of the two agents
    r = corrcoef(spikes(:, order(a1)), spikes(:, order(a2)));
    similar = r(1, 2) >= opts.MinCorr && ...
        pooled_violations <= violations(k) + violations(k + 1);
    peak_between = any(peaks >= a1 & peaks <= a2);
    adjacent = (a2 - a1) <= 150 && ~peak_between;

    if similar || adjacent
        % merging, keep the agent with the lower RD
        if RD(order(a1)) < RD(order(a2))
            merged(f) = a1;
            f = f + 1;
            k = k + 1;
            did_merge = true;
        else
            merged(f) = a2;
        end
    elseif k == n_agents - 1
        % last pair
        if did_merge
            merged(f) = a2;
        else
            merged(f:f + 1) = [a1 a2];
        end
    else
        % no merging
        merged(f) = a1;
        f = f + 1;
        did_merge = false;
    end
    k = k + 1;
end

if isempty(merged)
    merged = agents;
end
end
