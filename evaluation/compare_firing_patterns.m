function [map, off, match, index] = compare_firing_patterns(s1, s2, tol)
%COMPARE_FIRING_PATTERNS Match the units of two spike sorting results.
%   [MAP, OFF, MATCH, INDEX] = COMPARE_FIRING_PATTERNS(S1, S2) compares two
%   sorting results given as [time label] matrices (times in seconds,
%   labels 1, 2, ...; rows with label 0 are ignored).
%
%   MAP(i)   - unit of S2 matched to unit i of S1 (0 if none)
%   OFF(i)   - median time offset between unit i and its match (s)
%   MATCH    - number of coincident spikes for each pair of matched units
%   INDEX    - struct array with the indices of coincident (ok) and
%              non-coincident (err) spikes of S1 for each pair of units
%
%   Two spikes coincide if their times differ by less than TOL seconds
%   (default 0.01) after removing the offset between the two units.
%
%   Adapted from the annotation comparison of EMGlab 1.03
%   (emgcompare.m, Copyright (c) 2006-2009 Kevin C. McGill and others),
%   which is licensed under the Aladdin Free Public License. Modified by
%   Mohsen Rastegari: default tolerance changed from 2 ms to 10 ms, and
%   INDEX added as an output.

if nargin < 3
    tol = 0.01;
end

map = [];
off = [];
match = [];
index = struct('err', {}, 'ok', {});
if isempty(s1) || isempty(s2)
    return
end

n1 = max(s1(:,2));
n2 = max(s2(:,2));
map = zeros(n1, 1);
off = zeros(n1, 1);
match = zeros(n1, n2);
rmatch = match;
qmatch = match;
moff = match;

% time interval common to both results
p0 = max(min(s1(:,1)), min(s2(:,1))) - tol;
q0 = min(max(s1(:,1)), max(s2(:,1))) + tol;

% comparing the firing pattern of each pair of units
for i1 = 1:n1
    t1 = s1(s1(:,2) == i1, 1);
    if isempty(t1)
        continue
    end
    m1 = sum(t1 > p0 & t1 < q0);
    for i2 = 1:n2
        t2 = s2(s2(:,2) == i2, 1);
        if isempty(t2)
            continue
        end
        m2 = sum(t2 > p0 & t2 < q0);
        p = max(t1(1), t2(1)) - tol;
        q = min(t1(end), t2(end)) + tol;
        x1 = t1(t1 > p & t1 < q);
        x2 = t2(t2 > p & t2 < q);
        if isempty(x1) || isempty(x2)
            continue
        end
        % distance to the nearest spike of the other unit, after removing
        % the median offset between the two units
        d = x1 - nearest_value(x2, x1);
        o = median(d(abs(d) < 0.01));
        if isnan(o)
            o = 0;
        end
        coincident = abs(d - o) < tol;
        index(i1, i2).err = find(~coincident);
        index(i1, i2).ok = find(coincident);
        n = sum(coincident);
        match(i1, i2) = n;
        rmatch(i1, i2) = n / min(numel(x1), numel(x2));
        qmatch(i1, i2) = n / max(m1, m2);
        moff(i1, i2) = o;
    end
end

% keep only the best match of every unit of S2
match(qmatch < 0.7 & (rmatch < 0.25 | match < 6)) = 0;
for i2 = 1:n2
    [b, i1] = max(match(:, i2));
    match(:, i2) = 0;
    match(i1, i2) = b;
end

% matched unit of S2 for each unit of S1
for i1 = 1:n1
    [b, i2] = max(match(i1, :));
    if qmatch(i1, i2) > 0.7 || (b > 5 && rmatch(i1, i2) > 0.25)
        map(i1) = i2;
        off(i1) = moff(i1, i2);
    end
end
end

function y1 = nearest_value(x, y)
% Elements of the sorted vector X that are nearest to the elements of Y.
% From EMGlab 1.03 (nearest.m).
lx = numel(x);
ly = numel(y);
if lx == 0 || ly == 0
    y1 = [];
    return
elseif lx == 1 && ly == 1
    y1 = x;
    return
elseif ly == 1
    if y < x(1)
        y1 = x(1);
    elseif y > x(lx)
        y1 = x(lx);
    else
        i = find(y > x, 1, 'last');
        y1 = x(i + (x(i+1) - y < y - x(i)));
    end
    return
end

x = x(:);
y = y(:);
y1 = zeros(numel(y), 1);
below = y <= x(1);
above = y >= x(lx);
i2 = find(~below & ~above);
[~, i] = sort([x; y(i2)]);
ui(i) = 1:numel(i);
u = ui(lx + 1:numel(ui)) - (1:numel(i2));
y1(below) = x(1);
if ~isempty(i2)
    y1(i2) = x(u + round((y(i2) - x(u)) ./ (x(u+1) - x(u)))');
end
y1(above) = x(lx);
end
