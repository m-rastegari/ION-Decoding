%% Sorting a recording without the graphical interface
% This script runs the ION-Decoding algorithm on a recording and compares
% the result with the ground truth. By default it uses a synthetic
% recording; set DATA_FILE to sort one of your own recordings instead. The
% file must contain the signal in a variable named DATA.

root = fileparts(fileparts(mfilename('fullpath')));
addpath(root);
ion_setup();

data_file = '';   % e.g. 'simulation_1.mat'
fs = 24000;       % sampling frequency (Hz)

if isempty(data_file)
    [data, gold, fs] = make_synthetic_recording(60);
else
    s = load(data_file, 'data');
    data = s.data;
    gold = [];
end

%% Sorting
tic
result = sort_spikes(data, fs);
fprintf('%d spikes detected, %d units found in %.1f s.\n', ...
    numel(result.spike_times), numel(result.agents), toc);

fr = firing_rates(result.spike_times, result.labels, numel(result.agents));
for k = 1:numel(fr)
    fprintf('  unit %2d: %5d spikes, %6.2f Hz\n', k, nnz(result.labels == k), fr(k));
end

figure('Name', 'Reachability plot');
rd = result.RD(result.order);
plot(rd)
hold on
plot(result.agents, rd(result.agents), 'r*')
hold off
xlabel('Order')
ylabel('RD')

%% Comparison with the ground truth
if ~isempty(gold)
    classified = result.labels' ~= 0;
    sorted = [result.spike_times(classified), result.labels(classified)'];
    [accuracy, rates, pairs] = agreement_rate(sorted, gold);
    for k = 1:size(pairs, 1)
        fprintf('  unit %d -> true unit %d: accuracy %.3f, rate %.2f Hz (true %.2f Hz)\n', ...
            pairs(k, 1), pairs(k, 2), accuracy(k), rates(k, 1), rates(k, 2));
    end
end
