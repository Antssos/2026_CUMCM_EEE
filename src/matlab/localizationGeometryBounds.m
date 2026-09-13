function [bounds, details] = localizationGeometryBounds( ...
    secondPoints, errorDeg, angleStepDeg)
%LOCALIZATIONGEOMETRYBOUNDS 第二次观测后最坏直径与MEC半径的内外包界。
% 每行返回[直径下界,直径上界,MEC半径下界,MEC半径上界]。
arguments
    secondPoints (:,2) double {mustBeFinite}
    errorDeg (1,1) double {mustBePositive,mustBeLessThan(errorDeg,90)} = 1
    angleStepDeg (1,1) double {mustBePositive,mustBeLessThanOrEqual(angleStepDeg,5)} = 0.05
end
[clearance, minimumSeparation, separationTolerance] = ...
    problem2FirstPriorClearance(secondPoints,errorDeg);
invalidRows = find(clearance <= minimumSeparation + separationTolerance);
if ~isempty(invalidRows)
    error("localizationGeometryBounds:SecondPointTooClose", ...
        "第二检测点第 %d 行到首次先验区域的最短距离为 %.9g m，" + ...
        "必须严格大于 %.9g m。", invalidRows(1), clearance(invalidRows(1)), ...
        minimumSeparation);
end
[outerPrior, innerPrior] = priorPolygons(1500,errorDeg,32);
bounds = zeros(size(secondPoints,1),4);
details = repmat(emptyDetails(),size(secondPoints,1),1);
for row = 1:size(secondPoints,1)
    [bounds(row,:),details(row)] = onePointBounds( ...
        outerPrior,innerPrior,secondPoints(row,:),errorDeg,angleStepDeg);
end
end
function [bounds, details] = onePointBounds( ...
    outerPrior,innerPrior,second,errorDeg,stepDeg)
innerRange = possibleObservedBearingRange(innerPrior,second,errorDeg);
outerRange = possibleObservedBearingRange(outerPrior,second,errorDeg);
[lowerBearings, lowerStep] = makeBearingGrid(innerRange,stepDeg);
[upperBearings, upperStep] = makeBearingGrid(outerRange,stepDeg);
diameterLower = 0;
mecLower = 0;
for bearing = lowerBearings
    inner = clipBearing(innerPrior,second,bearing,errorDeg);
    if isempty(inner)
        continue
    end
    diameterLower = max(diameterLower,polygonDiameter2D(inner));
    [~,radius] = minimumEnclosingCircle2D(inner);
    mecLower = max(mecLower,radius);
end
diameterUpper = 0;
mecUpper = 0;
for bearing = upperBearings
    outer = clipBearing( ...
        outerPrior,second,bearing,errorDeg+upperStep/2);
    if isempty(outer)
        continue
    end
    diameterUpper = max(diameterUpper,polygonDiameter2D(outer));
    [~,radius] = minimumEnclosingCircle2D(outer);
    mecUpper = max(mecUpper,radius);
end
bounds = [diameterLower,diameterUpper,mecLower,mecUpper];
details.innerObservedBearingRangeDeg = innerRange;
details.outerObservedBearingRangeDeg = outerRange;
details.lowerGridStepDeg = lowerStep;
details.upperGridStepDeg = upperStep;
details.lowerGridCount = numel(lowerBearings);
details.upperGridCount = numel(upperBearings);
end
function range = possibleObservedBearingRange(prior,second,errorDeg)
direction = mean(prior,1)-second;
reference = atan2d(direction(2),direction(1));
raw = atan2d(prior(:,2)-second(2),prior(:,1)-second(1));
unwrapped = reference + atan2d(sind(raw-reference),cosd(raw-reference));
range = [min(unwrapped)-errorDeg,max(unwrapped)+errorDeg];
end
function [bearings, actualStep] = makeBearingGrid(range,requestedStep)
width = range(2)-range(1);
count = max(1,ceil(width/requestedStep));
actualStep = width/count;
bearings = linspace(range(1),range(2),count+1);
end
function [outer,inner] = priorPolygons(maxRange,errorDeg,arcSteps)
phi = deg2rad(linspace(-errorDeg,errorDeg,arcSteps+1));
outer = [0,0; maxRange*cos(phi(1)),maxRange*sin(phi(1))];
for k = 1:arcSteps
    mid = (phi(k)+phi(k+1))/2;
    radius = maxRange/cos((phi(k+1)-phi(k))/2);
    outer(end+1,:) = radius*[cos(mid),sin(mid)]; %#ok<AGROW>
end
outer(end+1,:) = maxRange*[cos(phi(end)),sin(phi(end))];
inner = [0,0; maxRange*cos(phi(:)),maxRange*sin(phi(:))];
inner = clipHalfplane(inner,[-1,0],-5);
end
function poly = clipBearing(poly,station,bearing,errorDeg)
low = deg2rad(bearing-errorDeg);
high = deg2rad(bearing+errorDeg);
A = [sin(low),-cos(low); -sin(high),cos(high)];
b = A*station(:);
poly = clipHalfplane(poly,A(1,:),b(1));
poly = clipHalfplane(poly,A(2,:),b(2));
end
function diameter = polygonDiameter2D(points)
n = size(points,1);
diameter = 0;
for i = 1:n-1
    distances = hypot(points(i+1:end,1)-points(i,1), ...
        points(i+1:end,2)-points(i,2));
    if ~isempty(distances)
        diameter = max(diameter,max(distances));
    end
end
end
function out = clipHalfplane(poly,a,b)
out = zeros(0,2);
if isempty(poly), return, end
p = poly(end,:);
fp = dot(a,p)-b;
for k = 1:size(poly,1)
    q = poly(k,:);
    fq = dot(a,q)-b;
    if (fp <= 1e-9) ~= (fq <= 1e-9)
        out(end+1,:) = p + fp/(fp-fq)*(q-p); %#ok<AGROW>
    end
    if fq <= 1e-9, out(end+1,:) = q; end %#ok<AGROW>
    p = q;
    fp = fq;
end
end
function details = emptyDetails()
details = struct( ...
    "innerObservedBearingRangeDeg",[nan,nan], ...
    "outerObservedBearingRangeDeg",[nan,nan], ...
    "lowerGridStepDeg",nan, ...
    "upperGridStepDeg",nan, ...
    "lowerGridCount",0, ...
    "upperGridCount",0);
end
