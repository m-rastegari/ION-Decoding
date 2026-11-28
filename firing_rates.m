function fr = firing_rates(spike_times, labels, n_clusters)
%FIRING_RATES Robust firing rate of each cluster.
%   FR = FIRING_RATES(SPIKE_TIMES, LABELS, N) returns an N-by-1 vector with
%   the firing rate (Hz) of clusters 1 to N. The rate is the inverse of the
%   10% trimmed mean of the inter-spike intervals, which makes it robust to
%   missed and spurious detections. Clusters with fewer than two spikes get
%   a rate of NaN.

fr = nan(n_clusters, 1);
for k = 1:n_clusters
    isi = diff(spike_times(labels == k));
    if ~isempty(isi)
        fr(k) = 1 / trimmean(isi, 10);
    end
end
end
