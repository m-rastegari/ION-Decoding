function [RD, CD, order] = optics(x, k)
%OPTICS Ordering points to identify the clustering structure.
%   [RD, CD, ORDER] = OPTICS(X, K) orders the rows of X (objects by
%   variables) so that objects that are close to each other appear next to
%   each other. K is the number of neighbours used for the core distance,
%   i.e. the minimum number of objects considered as a cluster.
%
%   RD    - reachability distance of each object (1 x m)
%   CD    - core distance of each object (1 x m)
%   ORDER - order in which the objects were processed (1 x m)
%
%   Plotting RD(ORDER) gives the reachability plot, in which clusters show
%   up as valleys. Distances are squared Euclidean distances.
%
%   Example:
%       x = [randn(30,2)*.4; randn(40,2)*.5 + 4];
%       [RD, CD, order] = optics(x, 4);
%       bar(RD(order))
%
%   Adapted from the implementation by M. Daszykowski, Department of
%   Chemometrics, University of Silesia (2004).
%
%   References:
%   [1] M. Ankerst, M. Breunig, H.-P. Kriegel, J. Sander. OPTICS: Ordering
%       points to identify the clustering structure. Proc. ACM SIGMOD Int.
%       Conf. on Management of Data, 1999, pp. 49-60.
%   [2] M. Daszykowski, B. Walczak, D.L. Massart. Looking for natural
%       patterns in analytical data. 2. Tracing local density with OPTICS.
%       J. Chem. Inf. Comput. Sci. 42 (2002) 500-507.

m = size(x, 1);
if m <= k
    error('optics:tooFewObjects', ...
        'At least %d objects are needed for K = %d.', k + 1, k);
end

CD = zeros(1, m);
RD = 1e10 * ones(1, m);

% Calculate Core Distances
for i = 1:m
    D = sort(distances(x(i, :), x));
    CD(i) = D(k + 1);
end

% ordering, the next object is always the unprocessed one with the
% smallest reachability distance
order = zeros(1, m);
seeds = 1:m;
ind = 1;
for n = 1:m
    ob = seeds(ind);
    seeds(ind) = [];
    order(n) = ob;
    if isempty(seeds)
        break
    end
    % update the reachability distances of the remaining objects
    reach = max([CD(ob) * ones(1, numel(seeds)); distances(x(ob, :), x(seeds, :))]);
    closer = RD(seeds) > reach;
    RD(seeds(closer)) = reach(closer);
    [~, ind] = min(RD(seeds));
end

% the first object has no reachability distance
RD(1) = 1.1 * max(RD(2:m));
end

function D = distances(p, x)
% Squared Euclidean distance between the row vector P and each row of X
% (absolute difference for one-dimensional data).
if size(x, 2) == 1
    D = abs(p - x)';
else
    D = sum(((p - x).^2)', 1); %#ok<UDIM> keeps the summation order of the reference implementation
end
end
