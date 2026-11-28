function tests = test_sort_spikes
%TEST_SORT_SPIKES Tests of the ION-Decoding algorithm.
%   Run with:  results = runtests('tests')
tests = functiontests(localfunctions);
end

function setupOnce(tc)
root = fileparts(fileparts(mfilename('fullpath')));
addpath(root, fullfile(root, 'examples'));
ion_setup();
[data, gold, fs] = make_synthetic_recording(30);
tc.TestData.gold = gold;
tc.TestData.fs = fs;
tc.TestData.result = sort_spikes(data, fs);
end

function testOutputSizes(tc)
r = tc.TestData.result;
n = numel(r.spike_times);
verifySize(tc, r.spikes, [size(r.spikes, 1), n]);
verifySize(tc, r.labels, [1, n]);
verifyEqual(tc, sort(r.order), 1:n);
verifyEqual(tc, numel(r.filtered), numel(r.time));
end

function testFindsAllUnits(tc)
verifyNumElements(tc, tc.TestData.result.agents, 3);
end

function testFiringRates(tc)
% The estimated rates should match those of the matched true units,
% computed with the same estimator.
r = tc.TestData.result;
gold = tc.TestData.gold;
classified = r.labels' ~= 0;
sorted = [r.spike_times(classified), r.labels(classified)'];
[~, ~, pairs] = agreement_rate(sorted, gold);
fr_sorted = firing_rates(r.spike_times, r.labels, numel(r.agents));
fr_gold = firing_rates(gold(:, 1), gold(:, 2), max(gold(:, 2)));
verifyEqual(tc, fr_sorted(pairs(:, 1)), fr_gold(pairs(:, 2)), 'RelTol', 0.1);
end

function testAgreementWithGroundTruth(tc)
r = tc.TestData.result;
classified = r.labels' ~= 0;
sorted = [r.spike_times(classified), r.labels(classified)'];
[accuracy, ~, pairs] = agreement_rate(sorted, tc.TestData.gold);
verifyEqual(tc, sort(pairs(:, 2))', 1:3);
verifyGreaterThan(tc, accuracy, 0.9);
end

function testClassifyRejectsUncorrelatedSpikes(tc)
t = linspace(0, 2*pi, 32)';
templates = [sin(t), -sin(t)];
spikes = [0.9 * sin(t), -1.1 * sin(t), cos(t)];
verifyEqual(tc, classify_spikes(spikes, templates), [1 2 0]);
end

function testBandAboveNyquist(tc)
verifyError(tc, @() sort_spikes(randn(1, 1000), 10000), 'sort_spikes:band');
end

function testTooFewSpikes(tc)
verifyError(tc, @() sort_spikes(zeros(1, 24000)), 'sort_spikes:tooFewSpikes');
end
