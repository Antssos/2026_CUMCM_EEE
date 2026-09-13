function [center, radius, supportIndices] = minimumEnclosingCircle2D(points)
%MINIMUMENCLOSINGCIRCLE2D 求有限二维点集的最小包络圆。
% 固定种子的随机增量算法，不改变全局随机数状态。
arguments
    points (:,2) double {mustBeFinite}
end
if isempty(points)
    error("minimumEnclosingCircle2D:Empty","空点集没有最小包络圆。");
end
[uniquePoints,originalIndices] = unique(points,"rows","stable");
scale = max(1,max(abs(uniquePoints),[],"all"));
tol = 1e-10*scale;
stream = RandStream("mt19937ar","Seed",1729);
order = randperm(stream,size(uniquePoints,1));
shuffled = uniquePoints(order,:);
shuffledIndices = originalIndices(order);
circle = invalidCircle();
for i = 1:size(shuffled,1)
    if ~containsPoint(circle,shuffled(i,:),tol)
        circle = makeCircleOnePoint( ...
            shuffled(1:i,:),shuffledIndices(1:i),i,tol);
    end
end
center = circle.center;
radius = circle.radius;
supportIndices = circle.support;
maximumDistance = max(hypot(points(:,1)-center(1),points(:,2)-center(2)));
if maximumDistance > radius+10*tol
    error("minimumEnclosingCircle2D:InternalCoverage", ...
        "增量算法返回的圆未覆盖全部输入点。最大漏出量为 %.9g。", ...
        maximumDistance-radius);
end
radius = max(radius,maximumDistance);
end
function circle = makeCircleOnePoint(points,indices,last,tol)
p = points(last,:);
pIndex = indices(last);
circle = pointCircle(p,pIndex);
for j = 1:last-1
    if containsPoint(circle,points(j,:),tol)
        continue
    end
    if circle.radius <= tol
        circle = twoPointCircle(p,pIndex,points(j,:),indices(j));
    else
        circle = makeCircleTwoPoints( ...
            points(1:j,:),indices(1:j),p,pIndex,points(j,:),indices(j),tol);
    end
end
end
function circle = makeCircleTwoPoints(points,indices,p,pIndex,q,qIndex,tol)
twoPoint = twoPointCircle(p,pIndex,q,qIndex);
if all(containsPoints(twoPoint,points,tol))
    circle = twoPoint;
    return
end
pq = q-p;
left = invalidCircle();
right = invalidCircle();
leftSide = -Inf;
rightSide = Inf;
for k = 1:size(points,1)
    r = points(k,:);
    if containsPoint(twoPoint,r,tol)
        continue
    end
    crossValue = cross2(pq,r-p);
    candidate = circumcircle(p,pIndex,q,qIndex,r,indices(k),tol);
    if candidate.radius < 0
        continue
    end
    centerSide = cross2(pq,candidate.center-p);
    if crossValue > 0 && centerSide > leftSide
        left = candidate;
        leftSide = centerSide;
    elseif crossValue < 0 && centerSide < rightSide
        right = candidate;
        rightSide = centerSide;
    end
end
if left.radius < 0
    circle = right;
elseif right.radius < 0
    circle = left;
elseif left.radius <= right.radius
    circle = left;
else
    circle = right;
end
if circle.radius < 0
    circle = farthestPairCircle([points;p],[indices;pIndex]);
end
end
function circle = pointCircle(point,index)
circle.center = point;
circle.radius = 0;
circle.support = index;
end
function circle = twoPointCircle(p,pIndex,q,qIndex)
circle.center = (p+q)/2;
circle.radius = norm(p-circle.center);
circle.support = [pIndex,qIndex];
end
function circle = farthestPairCircle(points,indices)
bestDistance = -Inf;
circle = invalidCircle();
for i = 1:size(points,1)-1
    for j = i+1:size(points,1)
        distance = sum((points(i,:)-points(j,:)).^2);
        if distance > bestDistance
            bestDistance = distance;
            circle = twoPointCircle( ...
                points(i,:),indices(i),points(j,:),indices(j));
        end
    end
end
if size(points,1) == 1
    circle = pointCircle(points(1,:),indices(1));
end
end
function circle = circumcircle(p,pIndex,q,qIndex,r,rIndex,tol)
M = 2*[q-p;r-p];
if abs(det(M)) <= tol*max(1,norm(M,"fro"))
    circle = invalidCircle();
    return
end
rhs = [dot(q,q)-dot(p,p);dot(r,r)-dot(p,p)];
circle.center = (M\rhs).';
circle.radius = norm(p-circle.center);
circle.support = [pIndex,qIndex,rIndex];
end
function circle = invalidCircle()
circle.center = [nan,nan];
circle.radius = -1;
circle.support = zeros(1,0);
end
function yes = containsPoint(circle,point,tol)
yes = circle.radius >= 0 && ...
    hypot(point(1)-circle.center(1),point(2)-circle.center(2)) <= ...
    circle.radius+tol;
end
function yes = containsPoints(circle,points,tol)
yes = circle.radius >= 0 & ...
    hypot(points(:,1)-circle.center(1),points(:,2)-circle.center(2)) <= ...
    circle.radius+tol;
end
function value = cross2(a,b)
value = a(1)*b(2)-a(2)*b(1);
end
