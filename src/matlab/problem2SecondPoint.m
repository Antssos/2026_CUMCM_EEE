function result = problem2SecondPoint(figureFile, resultFile)
%PROBLEM2SECONDPOINT 仅以最坏最小包络圆半径选择第二检测点。
% 在固定安全域网格上最小化连续未来播报的最坏MEC半径上界。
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
[centers,radii] = activeReceptionDisks(epsDeg);
searchLower = [-1000,0];
searchUpper = [1800,1200];
feasibilityTolerance = 1e-7;
spatialStepM = 50;
angleStepDeg = 0.10;
priorArcSteps = 32;
baselinePoint = [750,600];
historicalMecPoint = [823.476228,574.452046];
candidates = makeFullDomainCandidates( ...
    searchLower,searchUpper,spatialStepM,centers,radii, ...
    epsDeg,feasibilityTolerance);
candidates = filterCandidates( ...
    unique([candidates;baselinePoint;historicalMecPoint],"rows"), ...
    searchLower,searchUpper,centers,radii,epsDeg,feasibilityTolerance);
if isempty(candidates)
    error("problem2SecondPoint:NoFeasibleCandidates", ...
        "固定全域网格中没有满足接收保证和 5 m 严格分离的第二检测点。");
end
[candidateMecBounds,candidateDetails] = localizationMecBounds( ...
    candidates,epsDeg,angleStepDeg,priorArcSteps);
[~,best] = min(candidateMecBounds(:,2));
mecOptimalPoint = candidates(best,:).';
mecSymmetricPoint = [mecOptimalPoint(1);-mecOptimalPoint(2)];
mecBounds = candidateMecBounds(best,:);
mecSymmetricBounds = mecBounds;
baselineIndex = find(ismember(candidates,baselinePoint,"rows"),1);
historicalIndex = find(ismember(candidates,historicalMecPoint,"rows"),1);
referenceMecBounds = candidateMecBounds(baselineIndex,:);
historicalMecBounds = candidateMecBounds(historicalIndex,:);
certificateToleranceM = 1e-8;
competitive = candidateMecBounds(:,1) <= ...
    mecBounds(2)+certificateToleranceM;
competitivePoints = candidates(competitive,:);
competitiveMecBounds = candidateMecBounds(competitive,:);
other = true(size(candidates,1),1);
other(best) = false;
if any(other)
    mecCompetitorGap = min(candidateMecBounds(other,1))-mecBounds(2);
else
    mecCompetitorGap = Inf;
end
[optimalClearance,minimumSeparation,separationTolerance] = ...
    problem2FirstPriorClearance(mecOptimalPoint.',epsDeg);
optimalConstraint = max(activeConstraints( ...
    mecOptimalPoint,centers,radii,epsDeg));
symmetricConstraint = max(activeConstraints( ...
    mecSymmetricPoint,centers,radii,epsDeg));
result.mecOptimalPoint = mecOptimalPoint;
result.mecSymmetricPoint = mecSymmetricPoint;
result.mecBounds = mecBounds;
result.mecSymmetricBounds = mecSymmetricBounds;
result.referencePoint = baselinePoint.';
result.referenceMecBounds = referenceMecBounds;
result.historicalMecPoint = historicalMecPoint.';
result.historicalMecBounds = historicalMecBounds;
result.candidates = candidates;
result.candidateMecBounds = candidateMecBounds;
result.optimalDetails = candidateDetails(best);
result.competitivePoints = competitivePoints;
result.competitiveMecBounds = competitiveMecBounds;
result.spatialStepM = spatialStepM;
result.angleStepDeg = angleStepDeg;
result.priorArcSteps = priorArcSteps;
result.candidateCount = size(candidates,1);
result.competitiveCandidateCount = size(competitivePoints,1);
result.mecCertificateWidth = mecBounds(2)-mecBounds(1);
result.mecCompetitorGap = mecCompetitorGap;
result.optimalClearance = optimalClearance;
result.minimumSeparation = minimumSeparation;
result.separationTolerance = separationTolerance;
result.maxConstraint = optimalConstraint;
result.symmetricMaxConstraint = symmetricConstraint;
result.selectionCriterion = ...
    "仅最小化连续未来播报下最坏MEC半径的保守上界";
result.globalityStatement = ...
    "固定50 m全安全域网格加两个预声明参考点的有限候选集最优点，" + ...
    "不宣称连续域严格全局最优";
if strlength(resultFile) > 0
    names = ["工程基准";"历史MEC参考"; ...
        "MEC最优（上半支）";"MEC最优（对称点）"];
    points = [baselinePoint;historicalMecPoint; ...
        mecOptimalPoint.';mecSymmetricPoint.'];
    bounds = [referenceMecBounds;historicalMecBounds; ...
        mecBounds;mecSymmetricBounds];
    clearances = problem2FirstPriorClearance(points,epsDeg);
    violations = zeros(size(points,1),1);
    for row = 1:size(points,1)
        violations(row) = max(activeConstraints( ...
            points(row,:).',centers,radii,epsDeg));
    end
    output = table(names,points(:,1),points(:,2), ...
        bounds(:,1),bounds(:,2),bounds(:,2)-bounds(:,1), ...
        clearances,violations, ...
        VariableNames=["方案","局部x_m","局部y_m", ...
        "最坏MEC半径下界_m","最坏MEC半径上界_m","MEC证书宽度_m", ...
        "到首次先验最短距离_m","最大约束违反_m"]);
    writetable(output,resultFile);
end
if strlength(figureFile) > 0
    drawVisualization(figureFile,centers,radii,candidates, ...
        candidateMecBounds,baselinePoint,mecOptimalPoint,epsDeg);
end
if useCache
    cachedResult = result;
end
end
function [centers,radii] = activeReceptionDisks(errorDeg)
activeR = [5;5;1000;1000];
activePhi = deg2rad([-errorDeg;errorDeg;-errorDeg;errorDeg]);
centers = activeR.*[cos(activePhi),sin(activePhi)];
radii = 1000*ones(4,1);
end
function candidates = makeFullDomainCandidates( ...
    lowerBounds,upperBounds,stepM,centers,radii,errorDeg,tolerance)
diskLower = max(centers-radii,[],1);
diskUpper = min(centers+radii,[],1);
boxLower = max(lowerBounds,diskLower);
boxUpper = min(upperBounds,diskUpper);
x = makeAxisGrid(boxLower(1),boxUpper(1),stepM);
y = makeAxisGrid(boxLower(2),boxUpper(2),stepM);
[X,Y] = ndgrid(x,y);
candidates = filterCandidates([X(:),Y(:)], ...
    lowerBounds,upperBounds,centers,radii,errorDeg,tolerance);
end
function values = makeAxisGrid(lowerValue,upperValue,stepM)
firstInterior = ceil(lowerValue/stepM)*stepM;
lastInterior = floor(upperValue/stepM)*stepM;
if firstInterior <= lastInterior
    interior = firstInterior:stepM:lastInterior;
else
    interior = zeros(1,0);
end
values = unique([lowerValue,interior,upperValue]);
end
function candidates = filterCandidates( ...
    points,lowerBounds,upperBounds,centers,radii,errorDeg,tolerance)
insideBox = all(points >= lowerBounds-tolerance,2) & ...
    all(points <= upperBounds+tolerance,2);
points = points(insideBox,:);
feasible = false(size(points,1),1);
for row = 1:size(points,1)
    [gap,minGap]=problem2FirstPriorClearance(points(row,:),errorDeg);
    feasible(row)=gap>minGap&&max(activeConstraints( ...
        points(row,:).',centers,radii,errorDeg))<=tolerance;
end
candidates = points(feasible,:);
end
function c = activeConstraints(s,centers,radii,errorDeg)
s = s(:);
circleConstraints = hypot(s(1)-centers(:,1),s(2)-centers(:,2))-radii;
[clearance,minimumSeparation,separationTolerance] = ...
    problem2FirstPriorClearance(s.',errorDeg);
c = [circleConstraints;minimumSeparation+separationTolerance-clearance];
end
function drawVisualization(fileName,centers,radii, ...
    candidates,candidateMecBounds,baselinePoint,mecOptimalPoint,epsDeg)
fig = figure("Visible","off","Color","w","Position",[80,80,1500,680]);
theme(fig,"light");
layout = tiledlayout(fig,1,2,"TileSpacing","compact","Padding","compact");
ax1 = nexttile(layout);
set(ax1,"Color","w","XColor",[0.15,0.15,0.15], ...
    "YColor",[0.15,0.15,0.15],"GridColor",[0.75,0.75,0.75]);
x = linspace(-250,1150,300);
y = linspace(-1050,1050,360);
[X,Y] = meshgrid(x,y);
constraintSurface = -inf(size(X));
for k = 1:4
    constraintSurface = max(constraintSurface, ...
        hypot(X-centers(k,1),Y-centers(k,2))-radii(k));
end
[clearance,minimumSeparation,separationTolerance] = ...
    problem2FirstPriorClearance([X(:),Y(:)],epsDeg);
separationSurface = reshape( ...
    minimumSeparation+separationTolerance-clearance,size(X));
constraintSurface = max(constraintSurface,separationSurface);
hRegion = imagesc(ax1,x,y,ones(size(constraintSurface)));
hRegion.AlphaData = 0.24*(constraintSurface <= 0);
ax1.YDir = "normal";
colormap(ax1,turbo(256));
hold(ax1,"on");
[~,hBoundary] = contour(ax1,X,Y,constraintSurface,[0,0], ...
    "LineWidth",2.2,"LineColor",[0.05,0.30,0.65]);
hCandidates = scatter(ax1,candidates(:,1),candidates(:,2), ...
    30,candidateMecBounds(:,2),"filled","MarkerFaceAlpha",0.75);
hBaseline = plot(ax1,baselinePoint(1),baselinePoint(2),"s", ...
    "MarkerSize",9,"MarkerFaceColor",[0.15,0.15,0.15], ...
    "MarkerEdgeColor","w");
hOptimal = plot(ax1,mecOptimalPoint(1),mecOptimalPoint(2),"d", ...
    "MarkerSize",11,"MarkerFaceColor",[0.85,0.12,0.12], ...
    "MarkerEdgeColor","w");
plot(ax1,mecOptimalPoint(1),-mecOptimalPoint(2),"d", ...
    "MarkerSize",11,"MarkerFaceColor",[0.85,0.12,0.12], ...
    "MarkerEdgeColor","w","HandleVisibility","off");
t = linspace(0,2*pi,400);
for k = 1:4
    plot(ax1,centers(k,1)+radii(k)*cos(t), ...
        centers(k,2)+radii(k)*sin(t), ...
        "Color",[0.60,0.60,0.60],"LineWidth",0.7, ...
        "HandleVisibility","off");
end
rLine = [5,1500];
plot(ax1,rLine*cosd(epsDeg),rLine*sind(epsDeg), ...
    "Color",[0.35,0.35,0.35],"HandleVisibility","off");
plot(ax1,rLine*cosd(epsDeg),-rLine*sind(epsDeg), ...
    "Color",[0.35,0.35,0.35],"HandleVisibility","off");
axis(ax1,"equal");
xlim(ax1,[-250,1150]);
ylim(ax1,[-1050,1050]);
grid(ax1,"on");
xlabel(ax1,"沿首次示向方向 / m");
ylabel(ax1,"垂直首次示向方向 / m");
title(ax1,"固定全安全域网格的MEC-only搜索");
legend(ax1,[hBoundary,hCandidates,hBaseline,hOptimal], ...
    ["安全域边界","固定网格候选","工程基准","MEC最优点"], ...
    "Location","southoutside","NumColumns",4);
cb = colorbar(ax1);
cb.Label.String = "最坏MEC半径上界 / m";
ax2 = nexttile(layout);
[~,order] = sort(candidateMecBounds(:,2),"ascend");
shown = order(1:min(12,numel(order)));
orderedBounds = candidateMecBounds(shown,:);
mid = mean(orderedBounds,2);
halfWidth = diff(orderedBounds,1,2)/2;
rank = (1:size(orderedBounds,1)).';
errorbar(ax2,rank,mid,halfWidth,"o","LineWidth",1.2, ...
    "MarkerFaceColor",[0.05,0.50,0.75],"Color",[0.05,0.35,0.60]);
hold(ax2,"on");
baselineIndex = find(ismember(candidates,baselinePoint,"rows"),1);
yline(ax2,candidateMecBounds(baselineIndex,2),"--","工程基准上界", ...
    "Color",[0.45,0.15,0.15],"LineWidth",1.2);
grid(ax2,"on");
xlabel(ax2,"MEC上界最小的候选");
ylabel(ax2,"最坏MEC半径 / m");
title(ax2,"候选MEC上下界证书");
xlim(ax2,[0.5,max(1.5,numel(rank)+0.5)]);
exportgraphics(fig,fileName,"Resolution",220,"BackgroundColor","white");
close(fig);
end
