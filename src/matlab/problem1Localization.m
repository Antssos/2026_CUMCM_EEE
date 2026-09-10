function result = problem1Localization(detectionPoints, bearings, errorDeg)
%PROBLEM1LOCALIZATION 计算示向度交会定位区域及其直径。
%   RESULT = PROBLEM1LOCALIZATION(POINTS, BEARINGS, ERRORDEG)
%   POINTS 为 n×2 检测点坐标，BEARINGS 为 n×1 示向度（度）。

if nargin < 3
    errorDeg = 1;
end

[A, b] = bearingHalfplanes(detectionPoints, bearings, errorDeg);

normalAngles = sort(mod(atan2(A(:, 2), A(:, 1)), 2*pi));
angleGaps = diff([normalAngles; normalAngles(1) + 2*pi]);
if max(angleGaps) >= pi - 1e-12
    error("problem1Localization:Unbounded", ...
        "观测几何不能形成有界定位区域，需要增加不同方位的检测点。");
end

tol = 1e-8 * max(1, max(abs(b)));
candidates = zeros(0, 2);
for i = 1:size(A, 1)-1
    for j = i+1:size(A, 1)
        M = A([i, j], :);
        if abs(det(M)) <= 1e-12
            continue
        end
        point = M \ b([i, j]);
        if all(A * point <= b + tol)
            candidates(end+1, :) = point.'; %#ok<AGROW>
        end
    end
end

candidates = unique(candidates, "rows");
if size(candidates, 1) < 3
    error("problem1Localization:Degenerate", ...
        "定位区域为空或退化，不能形成二维多边形。");
end

hullIndex = convhull(candidates(:, 1), candidates(:, 2));
vertices = candidates(hullIndex(1:end-1), :);
if polyarea(vertices(:, 1), vertices(:, 2)) <= tol
    error("problem1Localization:Degenerate", ...
        "定位区域为空或退化，不能形成二维多边形。");
end

dx = vertices(:, 1) - vertices(:, 1).';
dy = vertices(:, 2) - vertices(:, 2).';
distanceMatrix = hypot(dx, dy);
[diameter, linearIndex] = max(distanceMatrix, [], "all");
[i, j] = ind2sub(size(distanceMatrix), linearIndex);
diameterPair = vertices([i, j], :);

circleCenter = mean(diameterPair, 1);
circleRadius = diameter / 2;
vertexRadii = hypot(vertices(:, 1) - circleCenter(1), ...
    vertices(:, 2) - circleCenter(2));
maximumCircleExcess = max(0, max(vertexRadii) - circleRadius);
[mecCenter, mecRadius, mecSupportIndices] = minimumEnclosingCircle(vertices);

result.vertices = vertices;
result.diameter = diameter;
result.diameterPair = diameterPair;
result.circleCenter = circleCenter;
result.circleRadius = circleRadius;
result.diameterCircleCovers = maximumCircleExcess <= 1e-8 * max(1, diameter);
result.maximumCircleExcess = maximumCircleExcess;
result.mecCenter = mecCenter;
result.mecRadius = mecRadius;
result.mecSupportIndices = mecSupportIndices;
result.mecSupportPoints = vertices(mecSupportIndices, :);
result.mecRadiusExcess = mecRadius - circleRadius;
end


function [A, b] = bearingHalfplanes(points, bearings, errorDeg)
n = size(points, 1);
A = zeros(2*n, 2);
b = zeros(2*n, 1);

for k = 1:n
    low = deg2rad(bearings(k) - errorDeg);
    high = deg2rad(bearings(k) + errorDeg);

    A(2*k-1, :) = [sin(low), -cos(low)];
    A(2*k, :) = [-sin(high), cos(high)];
    b(2*k-1:2*k) = A(2*k-1:2*k, :) * points(k, :).';
end
end


function [center, radius, supportIndices] = minimumEnclosingCircle(points)
n = size(points, 1);
scale = max(1, max(abs(points), [], "all"));
tol = 1e-10 * scale;
center = [nan, nan];
radius = inf;
supportIndices = zeros(1, 0);

for i = 1:n
    updateCircle(points(i, :), 0, i);
end

for i = 1:n-1
    for j = i+1:n
        candidateCenter = (points(i, :) + points(j, :)) / 2;
        candidateRadius = norm(points(i, :) - candidateCenter);
        updateCircle(candidateCenter, candidateRadius, [i, j]);
    end
end

for i = 1:n-2
    for j = i+1:n-1
        for k = j+1:n
            a = points(i, :);
            b = points(j, :);
            c = points(k, :);
            M = 2 * [b-a; c-a];
            if abs(det(M)) <= 1e-12 * max(1, norm(M, "fro")^2)
                continue
            end
            rhs = [dot(b, b)-dot(a, a); dot(c, c)-dot(a, a)];
            candidateCenter = (M \ rhs).';
            candidateRadius = norm(a - candidateCenter);
            updateCircle(candidateCenter, candidateRadius, [i, j, k]);
        end
    end
end

    function updateCircle(candidateCenter, candidateRadius, candidateSupport)
        distances = hypot(points(:, 1)-candidateCenter(1), ...
            points(:, 2)-candidateCenter(2));
        if all(distances <= candidateRadius + tol) && candidateRadius < radius - tol
            center = candidateCenter;
            radius = candidateRadius;
            supportIndices = candidateSupport;
        end
    end
end
