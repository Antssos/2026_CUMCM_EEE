function bounds = localizationMecBounds(secondPoints, errorDeg, angleStepDeg)
%LOCALIZATIONMECBOUNDS 连续第二示向度下最坏MEC半径的内外包界。
%   BOUNDS(:,1:2) 分别为下界和上界；每行对应一个第二检测点。
%   第二检测点必须与首次先验区域 F1 保持严格大于 5 m 的距离，
%   否则第二次观测可能只返回“过近”状态而非示向度，本函数会报错。

arguments
    secondPoints (:,2) double {mustBeFinite}
    errorDeg (1,1) double {mustBePositive,mustBeLessThan(errorDeg,90)} = 1
    angleStepDeg (1,1) double {mustBePositive,mustBeLessThanOrEqual(angleStepDeg,5)} = 0.05
end

[clearance, minimumSeparation, separationTolerance] = ...
    problem2FirstPriorClearance(secondPoints,errorDeg);
invalidRows = find(clearance <= minimumSeparation + separationTolerance);
if ~isempty(invalidRows)
    error("localizationMecBounds:SecondPointTooClose", ...
        "第二检测点第 %d 行到首次先验区域的最短距离为 %.9g m，" + ...
        "必须严格大于 %.9g m。", invalidRows(1), clearance(invalidRows(1)), ...
        minimumSeparation);
end

[outerPrior, innerPrior] = priorPolygons(1500,errorDeg,32);
bounds = zeros(size(secondPoints,1),2);
for row = 1:size(secondPoints,1)
    bounds(row,:) = onePointBounds( ...
        outerPrior,innerPrior,secondPoints(row,:),errorDeg,angleStepDeg);
end
end


function bounds = onePointBounds(outerPrior,innerPrior,second,errorDeg,stepDeg)
direction = mean(outerPrior,1)-second;
reference = atan2d(direction(2),direction(1));
raw = atan2d(outerPrior(:,2)-second(2),outerPrior(:,1)-second(1));
angles = reference + atan2d(sind(raw-reference),cosd(raw-reference));
lo = min(angles)-errorDeg;
hi = max(angles)+errorDeg;
count = max(1,ceil((hi-lo)/stepDeg));
actualStep = (hi-lo)/count;
bounds = [0,0];
for bearing = linspace(lo,hi,count+1)
    inner = clipBearing(innerPrior,second,bearing,errorDeg);
    outer = clipBearing(outerPrior,second,bearing,errorDeg+actualStep/2);
    if ~isempty(inner)
        [~,radius] = minimumEnclosingCircle2D(inner);
        bounds(1) = max(bounds(1),radius);
    end
    if ~isempty(outer)
        [~,radius] = minimumEnclosingCircle2D(outer);
        bounds(2) = max(bounds(2),radius);
    end
end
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
