function labels = classify_spikes(spikes, templates, min_corr)
%CLASSIFY_SPIKES Assign spikes to the nearest cluster agent.
%   LABELS = CLASSIFY_SPIKES(SPIKES, TEMPLATES) assigns each column of
%   SPIKES to the column of TEMPLATES with the smallest Euclidean distance.
%   The assignment is kept only if the correlation coefficient between the
%   spike and that template is at least 0.8; otherwise the label is 0
%   (unclassified). LABELS is a row vector with one entry per spike.
%
%   LABELS = CLASSIFY_SPIKES(SPIKES, TEMPLATES, MIN_CORR) uses MIN_CORR as
%   the correlation threshold.
%
%   See also SORT_SPIKES.

if nargin < 3
    min_corr = 0.8;
end

n_spikes = size(spikes, 2);
n_templates = size(templates, 2);
labels = zeros(1, n_spikes);
if n_templates == 0
    return
end

% nearest cluster agent (minimum Euclidean distance)
dist = zeros(n_templates, n_spikes);
for k = 1:n_templates
    dist(k, :) = sum((spikes - templates(:, k)).^2, 1);
end
[~, nearest] = min(dist, [], 1);

% the spike is accepted only if it is correlated with that agent
for i = 1:n_spikes
    r = corrcoef(spikes(:, i), templates(:, nearest(i)));
    if r(1, 2) >= min_corr
        labels(i) = nearest(i);
    end
end
end
