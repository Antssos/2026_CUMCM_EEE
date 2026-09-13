function [clearance, minimumSeparation, separationTolerance] = ...
    problem2FirstPriorClearance(secondPoints, errorDeg)
%PROBLEM2FIRSTPRIORCLEARANCE 第二检测点到首次先验区域的最短距离。
% F1={r(cos(phi),sin(phi)):5<=r<=1500,|phi|<=ERRORDEG}。
arguments
    secondPoints (:,2) double {mustBeFinite}
    errorDeg (1,1) double {mustBePositive,mustBeLessThan(errorDeg,90)} = 1
end
minimumSourceRange = 5;
maximumSourceRange = 1500;
minimumSeparation = 5;
separationTolerance = 0;
points = secondPoints;
radii = hypot(points(:,1), points(:,2));
angles = atan2(points(:,2), points(:,1));
halfAngle = deg2rad(errorDeg);
inAngularSpan = abs(angles) <= halfAngle;
clearance = zeros(size(points,1),1);
insideRadialSpan = radii >= minimumSourceRange & radii <= maximumSourceRange;
clearance(inAngularSpan & insideRadialSpan) = 0;
clearance(inAngularSpan & radii < minimumSourceRange) = ...
    minimumSourceRange - radii(inAngularSpan & radii < minimumSourceRange);
clearance(inAngularSpan & radii > maximumSourceRange) = ...
    radii(inAngularSpan & radii > maximumSourceRange) - maximumSourceRange;
if any(~inAngularSpan)
    lowerRay = [cos(-halfAngle), sin(-halfAngle)];
    upperRay = [cos(halfAngle), sin(halfAngle)];
    lowerDistance = pointToSegmentDistance(points, ...
        minimumSourceRange*lowerRay, maximumSourceRange*lowerRay);
    upperDistance = pointToSegmentDistance(points, ...
        minimumSourceRange*upperRay, maximumSourceRange*upperRay);
    clearance(~inAngularSpan) = min(lowerDistance(~inAngularSpan), ...
        upperDistance(~inAngularSpan));
end
end
function distance = pointToSegmentDistance(points, startPoint, endPoint)
segment = endPoint - startPoint;
parameter = ((points - startPoint) * segment.') / dot(segment,segment);
parameter = min(1,max(0,parameter));
projection = startPoint + parameter.*segment;
distance = hypot(points(:,1)-projection(:,1), points(:,2)-projection(:,2));
end
