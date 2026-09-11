function result = problem2SecondPoint(figureFile, resultFile)
%PROBLEM2SECONDPOINT 鲁棒直径初筛后以最坏MEC半径复评第二检测点。
%   第二次测量前同时枚举首次先验中的可能源位置与未来可能播报
%   方位。近似定位尺度只用于连续优化产生种子；有限候选点先按
%   最坏定位区域直径上界筛选，最终按最坏MEC半径上界选择，并以
%   直径上界作为同等MEC表现下的次级判据。

persistent cachedResult
useCache = nargin == 0;
if useCache && ~isempty(cachedResult)
    result = cachedResult;
    return
end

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
lowerBounds = [-1000; 0];
upperBounds = [1800; 1200];
nonlcon = @(s) activeConstraints(s, centers, radii, epsDeg);
constraintTolerance = 1e-8;

options = optimoptions("fminimax", "Display", "off", ...
    "MaxIterations", 500, "MaxFunctionEvaluations", 2e5, ...
    "ConstraintTolerance", constraintTolerance, "OptimalityTolerance", 1e-8);

[anglePoint, angleFval, angleMaxFval, angleExitflag, angleOutput] = fminimax( ...
    @(s) -intersectionAngle(s, sourceGrid), [671; 746], ...
    [], [], [], [], lowerBounds, upperBounds, nonlcon, options);
angleOptimization = validateMinimaxResult("最大最坏交会角", ...
    anglePoint,angleFval,angleMaxFval,angleExitflag,angleOutput, ...
    lowerBounds,upperBounds,nonlcon,constraintTolerance);

[optimalPoint, errorFval, errorMaxFval, errorExitflag, errorOutput] = fminimax( ...
    @(s) localizationScale(s, sourceGrid, epsDeg), [823.5; 574.5], ...
    [], [], [], [], lowerBounds, upperBounds, nonlcon, options);
errorOptimization = validateMinimaxResult("近似 minimax 定位尺度", ...
    optimalPoint,errorFval,errorMaxFval,errorExitflag,errorOutput, ...
    lowerBounds,upperBounds,nonlcon,constraintTolerance);

baselinePoint = [750; 600];
angleMetrics = candidateMetrics(anglePoint, validationGrid, epsDeg, centers, radii);
optimalMetrics = candidateMetrics(optimalPoint, validationGrid, epsDeg, centers, radii);
baselineMetrics = candidateMetrics(baselinePoint, validationGrid, epsDeg, centers, radii);

% 从三类互补种子周围生成有限候选集：交会角点提供侧向几何，
% 近似minimax点提供连续搜索结果，工程基准点用于防止局部遗漏。
% 后续真实多边形评价同时给出鲁棒直径与MEC内外包界。
[dx, dy] = ndgrid(-60:20:60);
offsets = [dx(:),dy(:)];
seedPoints = [optimalPoint.'; anglePoint.'; baselinePoint.'];
candidates = zeros(0,2);
for seed = 1:size(seedPoints,1)
    candidates = [candidates; seedPoints(seed,:) + offsets]; %#ok<AGROW>
end
candidates = unique([candidates; seedPoints],"rows");
feasible = candidates(:,2) >= 0;
for k = 1:size(candidates,1)
    feasible(k) = feasible(k) && max(activeConstraints( ...
        candidates(k,:).', centers, radii, epsDeg)) <= 1e-7;
end
candidates = candidates(feasible,:);
if isempty(candidates)
    error("problem2SecondPoint:NoFeasibleCandidates", ...
        "优化结果周围没有同时满足接收保证和 5 m 分离要求的候选第二检测点。");
end

coarseStepDeg = 0.25;
fineStepDeg = 0.05;
coarseGeometryBounds = localizationGeometryBounds( ...
    candidates,epsDeg,coarseStepDeg);

% 对应注释公式中的最坏定位直径：先最小化直径上界，并用MEC上界
% 打破并列。这里只做短名单筛选，不把近似尺度当作最终定位结论。
[~, order] = sortrows(coarseGeometryBounds(:,[2,4]),[1,2]);
shortlistSize = min(10,numel(order));
shortlist = candidates(order(1:shortlistSize),:);

fineGeometryBounds = localizationGeometryBounds( ...
    shortlist,epsDeg,fineStepDeg);

% 最终方向采用最坏MEC半径：优先最小化MEC上界，若数值上并列，
% 再选择最坏直径上界较小的候选点，不引入清除动作或时间权重。
[~, fineOrder] = sortrows(fineGeometryBounds(:,[4,2]),[1,2]);
best = fineOrder(1);
geometricPoint = shortlist(best,:).';
geometricBounds = fineGeometryBounds(best,:);
geometricMetrics = candidateMetrics(geometricPoint, validationGrid, epsDeg, centers, radii);

referencePoints = [anglePoint, optimalPoint, baselinePoint];
referenceGeometryBounds = localizationGeometryBounds( ...
    referencePoints.',epsDeg,fineStepDeg);

result.anglePoint = anglePoint;
result.optimalPoint = optimalPoint;
result.baselinePoint = baselinePoint;
result.geometricPoint = geometricPoint;
result.angleMetrics = angleMetrics;
result.optimalMetrics = optimalMetrics;
result.baselineMetrics = baselineMetrics;
result.geometricMetrics = geometricMetrics;
result.geometricDiameterBounds = geometricBounds(1:2);
result.geometricMecBounds = geometricBounds(3:4);
result.referenceDiameterBounds = referenceGeometryBounds(:,1:2);
result.referenceMecBounds = referenceGeometryBounds(:,3:4);
result.coarseGeometryBounds = coarseGeometryBounds;
result.fineGeometryBounds = fineGeometryBounds;
result.coarseAngleStepDeg = coarseStepDeg;
result.mecAngleStepDeg = fineStepDeg;
result.mecShortlistSize = size(shortlist,1);
result.candidateCount = size(candidates,1);
result.selectionCriterion = ...
    "最坏直径上界初筛；最坏MEC半径上界主选；最坏直径上界次选";
result.angleExitflag = angleExitflag;
result.errorExitflag = errorExitflag;
result.angleIterations = angleOutput.iterations;
result.errorIterations = errorOutput.iterations;
result.angleOptimization = angleOptimization;
result.errorOptimization = errorOptimization;

if strlength(resultFile) > 0
    names = ["最大最坏交会角"; "近似minimax"; "工程基准"; "MEC复评"];
    points = [anglePoint.'; optimalPoint.'; baselinePoint.'; geometricPoint.'];
    metrics = [angleMetrics; optimalMetrics; baselineMetrics; geometricMetrics];
    geometryBounds = [referenceGeometryBounds; geometricBounds];
    output = table(names, points(:,1), points(:,2), ...
        [metrics.minAngle].', [metrics.worstError].', ...
        geometryBounds(:,1), geometryBounds(:,2), ...
        geometryBounds(:,3), geometryBounds(:,4), ...
        [metrics.maxConstraint].', ...
        VariableNames=["方案","局部x_m","局部y_m","最坏交会角_deg", ...
        "近似最坏定位尺度_m","最坏直径下界_m","最坏直径上界_m", ...
        "最坏MEC半径下界_m","最坏MEC半径上界_m", ...
        "最大约束违反_m"]);
    writetable(output, resultFile);
end

if strlength(figureFile) > 0
    drawVisualization(figureFile, centers, radii, sourceGrid, ...
        anglePoint, optimalPoint, baselinePoint, geometricPoint, epsDeg);
end

if useCache
    cachedResult = result;
end
end


function G = makeSourceGrid(nR, nPhi, epsDeg)
r = linspace(5.001, 1500, nR).';
phi = deg2rad(linspace(-epsDeg, epsDeg, nPhi));
[rr, pp] = ndgrid(r, phi);
G = [rr(:).*cos(pp(:)), rr(:).*sin(pp(:))];
end


function [c, ceq] = activeConstraints(s, centers, radii, errorDeg)
s = s(:);
circleConstraints = hypot(s(1)-centers(:,1), s(2)-centers(:,2)) - radii;
[clearance, minimumSeparation, separationTolerance] = ...
    problem2FirstPriorClearance(s.',errorDeg);
c = [circleConstraints; minimumSeparation + separationTolerance - clearance];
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
metrics.maxConstraint = max(activeConstraints(s, centers, radii, epsDeg));
end


function certificate = validateMinimaxResult(label, point, fval, maxfval, ...
    exitflag, output, lowerBounds, upperBounds, nonlcon, constraintTolerance)
acceptedExitflags = [1, 4, 5];
point = point(:);
finitePoint = numel(point) == numel(lowerBounds) && all(isfinite(point));
finiteObjective = ~isempty(fval) && all(isfinite(fval(:))) && ...
    isscalar(maxfval) && isfinite(maxfval);

if finitePoint
    nonlinearConstraintViolation = max([0; nonlcon(point)]);
    boundViolation = max([0; lowerBounds-point; point-upperBounds]);
else
    nonlinearConstraintViolation = Inf;
    boundViolation = Inf;
end

certificate.exitflag = exitflag;
certificate.accepted = ismember(exitflag,acceptedExitflags) && finitePoint && ...
    finiteObjective && nonlinearConstraintViolation <= constraintTolerance && ...
    boundViolation <= constraintTolerance;
certificate.maxObjective = maxfval;
certificate.nonlinearConstraintViolation = nonlinearConstraintViolation;
certificate.boundViolation = boundViolation;
certificate.iterations = output.iterations;
certificate.functionCount = output.funcCount;

if ~certificate.accepted
    error("problem2SecondPoint:OptimizationFailed", ...
        "%s 优化未产生可接受结果：exitflag=%d，最大非线性约束违反=%.3g，" + ...
        "边界违反=%.3g。", label, exitflag, nonlinearConstraintViolation, ...
        boundViolation);
end
end


function drawVisualization(fileName, centers, radii, sourceGrid, ...
    anglePoint, optimalPoint, baselinePoint, geometricPoint, epsDeg)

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
[clearance, minimumSeparation, separationTolerance] = ...
    problem2FirstPriorClearance([X(:),Y(:)],epsDeg);
separationSurface = reshape(minimumSeparation + separationTolerance - clearance,size(X));
constraintSurface = max(constraintSurface,separationSurface);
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
hGeometric = plotPair(geometricPoint, "d", [0.05, 0.55, 0.70]);
axis equal;
xlim([-250, 1150]);
ylim([-1050, 1050]);
grid on;
xlabel("沿首次示向方向 / m");
ylabel("垂直首次示向方向 / m");
title("梯度保证接收域与第二检测点");
legend([hBoundary, hActive, hS1, hAngle, hOptimal, hBaseline, hGeometric], ...
    ["保证接收域边界", "活跃圆", "首次检测点", "最大交会角点", ...
    "近似minimax点", "工程基准点", "MEC复评点"], ...
    "Location", "southoutside", "NumColumns", 4);

ax2 = nexttile(layout);
set(ax2, "Color", "w", "XColor", [0.15, 0.15, 0.15], ...
    "YColor", [0.15, 0.15, 0.15], "GridColor", [0.75, 0.75, 0.75]);
x2 = linspace(0, 1020, 105);
y2 = linspace(0, 900, 95);
[X2, Y2] = meshgrid(x2, y2);
Z = nan(size(X2));
for q = 1:numel(X2)
    s = [X2(q); Y2(q)];
    if max(activeConstraints(s, centers, radii, epsDeg)) <= 0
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
plot(geometricPoint(1), geometricPoint(2), "d", "MarkerSize", 9, ...
    "MarkerFaceColor", [0.05, 0.55, 0.70], "MarkerEdgeColor", "w");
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
