function [accuracy, fr, pairs] = agreement_rate(sorted, gold)
%AGREEMENT_RATE Accuracy of a sorting result with respect to a ground truth.
%   [ACCURACY, FR, PAIRS] = AGREEMENT_RATE(SORTED, GOLD) compares the
%   sorting result SORTED with the ground truth GOLD. Both are [time label]
%   matrices with times in seconds.
%
%   PAIRS    - K-by-2 matrix of matched units, [unit in SORTED, unit in GOLD]
%   ACCURACY - K-by-1 agreement rate of each pair: the number of coincident
%              spikes divided by the spike count of the larger of the two
%              units
%   FR       - K-by-2 firing rates (Hz) of each pair, [SORTED GOLD]. The
%              rate of the sorted unit uses the 10% trimmed mean of the
%              inter-spike intervals, that of the ground truth the mean.
%
%   See also COMPARE_FIRING_PATTERNS.

% matching the units of the two results
[map, ~, match] = compare_firing_patterns(sorted, gold);

units = find(map ~= 0);
pairs = [units, map(units)];
accuracy = zeros(numel(units), 1);
fr = zeros(numel(units), 2);

for k = 1:numel(units)
    i = pairs(k, 1);
    j = pairs(k, 2);
    t1 = sorted(sorted(:,2) == i, 1);
    t2 = gold(gold(:,2) == j, 1);
    % accuracy and firing rates of each pair
    accuracy(k) = match(i, j) / max(numel(t1), numel(t2));
    fr(k, :) = [1 / trimmean(diff(t1), 10), 1 / mean(diff(t2))];
end
end
