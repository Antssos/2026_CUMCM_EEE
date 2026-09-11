function [center, radius, supportIndices] = minimumEnclosingCircle2D(points)
%MINIMUMENCLOSINGCIRCLE2D 求有限二维点集的最小包围圆。
%   圆由一个、两个或三个输入点支撑；适合交会定位产生的小顶点集。

arguments
    points (:,2) double {mustBeFinite}
end

if isempty(points)
    error("minimumEnclosingCircle2D:Empty", "空点集没有最小包围圆。");
end

n = size(points, 1);
tol = 1e-10 * max(1, max(abs(points), [], "all"));
center = [nan, nan];
radius = inf;
supportIndices = zeros(1, 0);

for i = 1:n
    consider(points(i, :), 0, i);
end
for i = 1:n-1
    for j = i+1:n
        candidateCenter = (points(i, :) + points(j, :)) / 2;
        consider(candidateCenter, norm(points(i, :) - candidateCenter), [i, j]);
    end
end
for i = 1:n-2
    for j = i+1:n-1
        for k = j+1:n
            a = points(i, :);
            M = 2 * [points(j, :)-a; points(k, :)-a];
            if abs(det(M)) <= 1e-12 * max(1, norm(M, "fro")^2)
                continue
            end
            rhs = [dot(points(j, :), points(j, :))-dot(a, a); ...
                dot(points(k, :), points(k, :))-dot(a, a)];
            candidateCenter = (M \ rhs).';
            consider(candidateCenter, norm(a-candidateCenter), [i, j, k]);
        end
    end
end

    function consider(candidateCenter, candidateRadius, candidateSupport)
        distances = hypot(points(:,1)-candidateCenter(1), ...
            points(:,2)-candidateCenter(2));
        if candidateRadius < radius-tol && all(distances <= candidateRadius+tol)
            center = candidateCenter;
            radius = candidateRadius;
            supportIndices = candidateSupport;
        end
    end
end
