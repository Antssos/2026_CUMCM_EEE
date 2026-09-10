function [center, radius, supportIndices] = minimumEnclosingCircle(points)
%MINIMUMENCLOSINGCIRCLE 求二维有限点集的最小包围圆。

n = size(points, 1);
if n == 0
    error("minimumEnclosingCircle:EmptyInput", "点集不能为空。");
end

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
