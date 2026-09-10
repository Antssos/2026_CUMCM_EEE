function result = problem2SecondPoint(figureFile, resultFile)
%PROBLEM2SECONDPOINT 标准局部情形下的第二检测点 minimax 优化。

if nargin < 1
    figureFile = "";
end
if nargin < 2
    resultFile = "";
end

epsDeg = 1;
sourceGrid = makeSourceGrid(181, 17, epsDeg);
validationGrid = makeSourceGrid(601, 61, epsDeg);

activeR = [5; 5; 1000; 1000];
activePhi = deg2rad([-epsDeg; epsDeg; -epsDeg; epsDeg]);
centers = activeR .* [cos(activePhi), sin(activePhi)];
radii = 1000 * ones(4, 1);
nonlcon = @(s) activeConstraints(s, centers, radii);

options = optimoptions("fminimax", "Display", "off", ...
    "MaxIterations", 500, "MaxFunctionEvaluations", 2e5, ...
    "ConstraintTolerance", 1e-8, "OptimalityTolerance", 1e-8);

[anglePoint, ~, ~, angleExitflag, angleOutput] = fminimax( ...
    @(s) -intersectionAngle(s, sourceGrid), [671; 746], ...
    [], [], [], [], [-1000; 0], [1800; 1200], nonlcon, options);

[optimalPoint, ~, ~, errorExitflag, errorOutput] = fminimax( ...
    @(s) localizationScale(s, sourceGrid, epsDeg), [823.5; 574.5], ...
    [], [], [], [], [-1000; 0], [1800; 1200], nonlcon, options);

baselinePoint = [750; 600];
angleMetrics = candidateMetrics(anglePoint, validationGrid, epsDeg, centers, radii);
optimalMetrics = candidateMetrics(optimalPoint, validationGrid, epsDeg, centers, radii);
baselineMetrics = candidateMetrics(baselinePoint, validationGrid, epsDeg, centers, radii);

result.anglePoint = anglePoint;
result.optimalPoint = optimalPoint;
result.baselinePoint = baselinePoint;
result.angleMetrics = angleMetrics;
result.optimalMetrics = optimalMetrics;
result.baselineMetrics = baselineMetrics;
result.angleExitflag = angleExitflag;
result.errorExitflag = errorExitflag;
result.angleIterations = angleOutput.iterations;
result.errorIterations = errorOutput.iterations;

if strlength(resultFile) > 0
    names = ["最大最坏交会角"; "minimax定位误差"; "工程基准"];
    points = [anglePoint.'; optimalPoint.'; baselinePoint.'];
    metrics = [angleMetrics; optimalMetrics; baselineMetrics];
    output = table(names, points(:,1), points(:,2), ...
        [metrics.minAngle].', [metrics.worstError].', [metrics.maxConstraint].', ...
        VariableNames=["方案","局部x_m","局部y_m","最坏交会角_deg", ...
        "最坏定位尺度_m","最大约束违反_m"]);
    writetable(output, resultFile);
end

if strlength(figureFile) > 0
    drawVisualization(figureFile, centers, radii, sourceGrid, ...
        anglePoint, optimalPoint, baselinePoint, epsDeg);
end
end


function G = makeSourceGrid(nR, nPhi, epsDeg)
r = linspace(5.001, 1500, nR).';
phi = deg2rad(linspace(-epsDeg, epsDeg, nPhi));
[rr, pp] = ndgrid(r, phi);
G = [rr(:).*cos(pp(:)), rr(:).*sin(pp(:))];
end


function [c, ceq] = activeConstraints(s, centers, radii)
c = hypot(s(1)-centers(:,1), s(2)-centers(:,2)) - radii;
ceq = [];
end


function beta = intersectionAngle(s, G)
v1 = -G;
v2 = s(:).' - G;
crossValue = abs(v1(:,1).*v2(:,2) - v1(:,2).*v2(:,1));
dotValue = v1(:,1).*v2(:,1) + v1(:,2).*v2(:,2);
beta = atan2d(crossValue, abs(dotValue));
end


function value = localizationScale(s, G, epsDeg)
r1 = hypot(G(:,1), G(:,2));
v1 = -G;
v2 = s(:).' - G;
r2 = hypot(v2(:,1), v2(:,2));
crossValue = abs(v1(:,1).*v2(:,2) - v1(:,2).*v2(:,1));
dotValue = v1(:,1).*v2(:,1) + v1(:,2).*v2(:,2);
sinBeta = crossValue ./ (r1.*r2);
cosBeta = dotValue ./ (r1.*r2);
value = 2*tand(epsDeg) ./ sinBeta .* ...
    sqrt(r1.^2 + r2.^2 + 2*r1.*r2.*abs(cosBeta));
end


function metrics = candidateMetrics(s, G, epsDeg, centers, radii)
metrics.minAngle = min(intersectionAngle(s, G));
metrics.worstError = max(localizationScale(s, G, epsDeg));
metrics.maxConstraint = max(activeConstraints(s, centers, radii));
end


function drawVisualization(fileName, centers, radii, sourceGrid, ...
    anglePoint, optimalPoint, baselinePoint, epsDeg)

fig = figure("Visible", "off", "Color", "w", "Position", [80, 80, 1500, 680]);
theme(fig, "light");
layout = tiledlayout(fig, 1, 2, "TileSpacing", "compact", "Padding", "compact");

ax1 = nexttile(layout);
set(ax1, "Color", "w", "XColor", [0.15, 0.15, 0.15], ...
    "YColor", [0.15, 0.15, 0.15], "GridColor", [0.75, 0.75, 0.75]);
x = linspace(-250, 1150, 360);
y = linspace(-1050, 1050, 420);
[X, Y] = meshgrid(x, y);
constraintSurface = -inf(size(X));
for k = 1:4
    constraintSurface = max(constraintSurface, ...
        hypot(X-centers(k,1), Y-centers(k,2))-radii(k));
end
hRegion = imagesc(ax1, x, y, ones(size(constraintSurface)));
hRegion.AlphaData = 0.35 * (constraintSurface <= 0);
ax1.YDir = "normal";
colormap(ax1, [0.82, 0.90, 0.98]);
hold on;
[~, hBoundary] = contour(X, Y, constraintSurface, [0, 0], "LineWidth", 2.3, ...
    "LineColor", [0.05, 0.35, 0.70]);
t = linspace(0, 2*pi, 500);
for k = 1:4
    h = plot(centers(k,1)+radii(k)*cos(t), centers(k,2)+radii(k)*sin(t), ...
        "Color", [0.55, 0.55, 0.55], "LineWidth", 0.8);
    if k == 1
        hActive = h;
    else
        h.HandleVisibility = "off";
    end
end
rLine = [5, 1500];
plot(rLine*cosd(epsDeg), rLine*sind(epsDeg), "Color", [0.35, 0.35, 0.35], ...
    "HandleVisibility", "off");
plot(rLine*cosd(epsDeg), -rLine*sind(epsDeg), "Color", [0.35, 0.35, 0.35], ...
    "HandleVisibility", "off");
hS1 = plot(0, 0, "o", "MarkerFaceColor", [0.45, 0.25, 0.70], ...
    "MarkerEdgeColor", "w");
hAngle = plotPair(anglePoint, "^", [0.10, 0.55, 0.20]);
hOptimal = plotPair(optimalPoint, "p", [0.85, 0.15, 0.15]);
hBaseline = plotPair(baselinePoint, "s", [0.15, 0.15, 0.15]);
axis equal;
xlim([-250, 1150]);
ylim([-1050, 1050]);
grid on;
xlabel("沿首次示向方向 / m");
ylabel("垂直首次示向方向 / m");
title("梯度保证接收域与第二检测点");
legend([hBoundary, hActive, hS1, hAngle, hOptimal, hBaseline], ...
    ["保证接收域边界", "活跃圆", "首次检测点", "最大交会角点", ...
    "minimax点", "工程基准点"], "Location", "southoutside", "NumColumns", 3);

ax2 = nexttile(layout);
set(ax2, "Color", "w", "XColor", [0.15, 0.15, 0.15], ...
    "YColor", [0.15, 0.15, 0.15], "GridColor", [0.75, 0.75, 0.75]);
x2 = linspace(0, 1020, 105);
y2 = linspace(0, 900, 95);
[X2, Y2] = meshgrid(x2, y2);
Z = nan(size(X2));
for q = 1:numel(X2)
    s = [X2(q); Y2(q)];
    if max(activeConstraints(s, centers, radii)) <= 0
        Z(q) = max(localizationScale(s, sourceGrid, epsDeg));
    end
end
Zplot = Z;
Zplot(Zplot > 180) = nan;
levels = linspace(120, 180, 13);
contourf(ax2, X2, Y2, Zplot, levels, "LineStyle", "none");
colormap(ax2, turbo(256));
clim(ax2, [120, 180]);
hold on;
contour(X2, Y2, Zplot, levels, "LineColor", [0.35, 0.35, 0.35], ...
    "LineWidth", 0.45);
plot(anglePoint(1), anglePoint(2), "^", "MarkerSize", 9, ...
    "MarkerFaceColor", [0.10, 0.55, 0.20], "MarkerEdgeColor", "w");
plot(optimalPoint(1), optimalPoint(2), "p", "MarkerSize", 12, ...
    "MarkerFaceColor", [0.85, 0.15, 0.15], "MarkerEdgeColor", "w");
plot(baselinePoint(1), baselinePoint(2), "s", "MarkerSize", 8, ...
    "MarkerFaceColor", [0.15, 0.15, 0.15], "MarkerEdgeColor", "w");
text(optimalPoint(1)-230, optimalPoint(2)-35, ...
    sprintf("minimax (%.1f, %.1f)", optimalPoint(1), optimalPoint(2)), ...
    "Color", "w", "FontWeight", "bold");
axis equal;
xlim([0, 1020]);
ylim([0, 900]);
grid on;
xlabel("局部 x / m");
ylabel("局部 y / m");
title("最坏定位尺度等高线（上半支）");
cb = colorbar(ax2);
cb.Label.String = "最坏定位尺度 / m（显示120–180）";

exportgraphics(fig, fileName, "Resolution", 220, "BackgroundColor", "white");
close(fig);
end


function h = plotPair(point, marker, color)
h = plot(point(1), point(2), marker, "MarkerSize", 9, ...
    "MarkerFaceColor", color, "MarkerEdgeColor", "w", "LineStyle", "none");
plot(point(1), -point(2), marker, "MarkerSize", 9, ...
    "MarkerFaceColor", color, "MarkerEdgeColor", "w", "LineStyle", "none", ...
    "HandleVisibility", "off");
end
