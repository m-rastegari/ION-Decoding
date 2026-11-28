function [data, gold, fs] = make_synthetic_recording(duration, seed)
%MAKE_SYNTHETIC_RECORDING Simple test recording with three units.
%   [DATA, GOLD, FS] = MAKE_SYNTHETIC_RECORDING(DURATION) returns DURATION
%   seconds (default 30) of a 24 kHz recording that contains three units
%   with Poisson firing at 8, 12 and 5 Hz in white noise. GOLD is the
%   ground truth as a [time label] matrix, with the time of the first
%   sample of each inserted spike.
%
%   [...] = MAKE_SYNTHETIC_RECORDING(DURATION, SEED) sets the seed of the
%   random number generator (default 1).

if nargin < 1
    duration = 30;
end
if nargin < 2
    seed = 1;
end

fs = 24000;
rates = [8 12 5];
noise_sd = 0.05;
dead_time = 60;   % samples (2.5 ms) between two spikes of the same unit

rng(seed);
n = round(duration * fs);
data = noise_sd * randn(1, n);

% spike waveforms of the three units (2 ms long)
t = (0:47) / fs;
gauss = @(c, w) exp(-((t - c) / w).^2);
waveforms = [
    -1.0 * gauss(0.5e-3, 0.15e-3) + 0.4 * gauss(1.0e-3, 0.30e-3)
     0.7 * gauss(0.5e-3, 0.20e-3) - 0.6 * gauss(1.1e-3, 0.25e-3)
    -0.6 * gauss(0.6e-3, 0.30e-3)
    ];
len = size(waveforms, 2);

% adding the spikes of each unit to the noise
gold = zeros(0, 2);
for unit = 1:numel(rates)
    isi = round(-log(rand(1, ceil(1.5 * duration * rates(unit)))) * fs / rates(unit)) + dead_time;
    onsets = cumsum(isi);
    onsets = onsets(onsets <= n - len);
    for s = onsets
        data(s:s + len - 1) = data(s:s + len - 1) + waveforms(unit, :);
    end
    gold = [gold; (onsets(:) - 1) / fs, repmat(unit, numel(onsets), 1)]; %#ok<AGROW>
end
gold = sortrows(gold);
end
