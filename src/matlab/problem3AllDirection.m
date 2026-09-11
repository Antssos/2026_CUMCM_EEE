function result = problem3AllDirection(figureFile, resultFile, seed, sourceCount, simulator)
%PROBLEM3ALLDIRECTION 问题3全向源的离线端到端演练。

if nargin < 1, figureFile = ""; end
if nargin < 2, resultFile = ""; end
if nargin < 3, seed = 20260911; end
if nargin < 4, sourceCount = 12; end

rng(seed, "twister");
cfg = struct(TargetRadius=1800, RingRadius=1150, ReceiveMin=1000, ...
    ReceiveMax=1500, BearingError=1, ClearThreshold=19.5, Speed=5);
[searchPoints, routeOrder, routeLength] = exactSearchRoute(cfg.RingRadius);
coverageWorst = validateCoverage(searchPoints, cfg.TargetRadius);
if nargin < 5 || isempty(simulator)
    simulator = problem3OfflineSimulator(seed, sourceCount, cfg);
end

blank = struct(Status="UNKNOWN", PositivePoints=zeros(0,2), Bearings=zeros(0,1), ...
    NoSignalPoints=zeros(0,2), SafePolygon=zeros(0,2), MecCenter=[nan,nan], ...
    MecRadius=inf, MecHistory=zeros(0,1), ObservationCount=0);
states = repmat(blank, 20, 1);

for q = 1:size(searchPoints, 1)
    point = searchPoints(q, :);
    for channel = 1:20
        if states(channel).Status ~= "UNKNOWN"
            continue
        end
        response = simulator.measure(point, channel, cfg);
        states(channel) = applyMeasurement(states(channel), point, response);
        if response.Type == "direction"
            states(channel) = updateGeometry(states(channel), cfg);
        elseif response.Type == "near" && simulator.clear(point, channel, cfg)
            states(channel).Status = "CLEARED";
        end
    end

    for channel = 1:20
        if states(channel).Status ~= "FOUND" || ...
                any(vecnorm(states(channel).PositivePoints-point, 2, 2) < 1e-8)
            continue
        end
        if usefulCrossing(states(channel), point) < 35
            continue
        end
        response = simulator.measure(point, channel, cfg);
        states(channel) = applyMeasurement(states(channel), point, response);
        simulator.Robot.OpportunisticCount = simulator.Robot.OpportunisticCount + 1;
        if response.Type == "direction"
            states(channel) = updateGeometry(states(channel), cfg);
        elseif response.Type == "near" && simulator.clear(point, channel, cfg)
            states(channel).Status = "CLEARED";
        end
    end
end

for channel = 1:20
    if states(channel).Status == "UNKNOWN"
        states(channel).Status = "ABSENT";
    end
end

pending = find([states.Status] == "FOUND");
while ~isempty(pending)
    centers = vertcat(states(pending).MecCenter);
    [~, nearest] = min(vecnorm(centers-simulator.Robot.Position, 2, 2));
    channel = pending(nearest);
    attempts = 0;
    while states(channel).Status == "FOUND" && attempts < 8
        attempts = attempts + 1;
        if states(channel).MecRadius <= cfg.ClearThreshold
            if simulator.clear(states(channel).MecCenter, channel, cfg)
                states(channel).Status = "CLEARED";
            end
            break
        end
        nextPoint = selectNextObservation(states(channel), searchPoints, cfg);
        response = simulator.measure(nextPoint, channel, cfg);
        states(channel) = applyMeasurement(states(channel), nextPoint, response);
        simulator.Robot.LocalizationCount = simulator.Robot.LocalizationCount + 1;
        if response.Type == "direction"
            states(channel) = updateGeometry(states(channel), cfg);
        elseif response.Type == "near" && simulator.clear(nextPoint, channel, cfg)
            states(channel).Status = "CLEARED";
        end
    end
    if states(channel).Status == "FOUND"
        states(channel).Status = "UNRESOLVED";
    end
    pending = find([states.Status] == "FOUND");
end

cleared = sum([states.Status] == "CLEARED");
if simulator.HasGroundTruth
    safeContains = true(20, 1);
    for channel = find(simulator.SourceExists).'
        polygon = states(channel).SafePolygon;
        safeContains(channel) = ~isempty(polygon) && inpolygon( ...
            simulator.SourcePosition(channel,1), simulator.SourcePosition(channel,2), ...
            polygon(:,1), polygon(:,2));
    end
    reportedSourceCount = sourceCount;
    clearRate = cleared/sourceCount;
    safeContainmentPassed = all(safeContains(simulator.SourceExists));
else
    reportedSourceCount = nan;
    clearRate = nan;
    safeContainmentPassed = nan;
end
robot = simulator.Robot;
result = struct(Seed=seed, SourceCount=reportedSourceCount, ClearedCount=cleared, ...
    ClearRate=clearRate, GroundTruthAvailable=simulator.HasGroundTruth, ...
    CoverageWorstDistance=coverageWorst, ...
    SearchRouteLength=routeLength, SearchRouteOrder=routeOrder, ...
    SearchPoints=searchPoints, SourcePosition=simulator.SourcePosition, ...
    SourceRadius=simulator.SourceRadius, SourceExists=simulator.SourceExists, ...
    States=states, Robot=robot, ...
    SafeContainmentPassed=safeContainmentPassed, ...
    UnresolvedCount=sum([states.Status] == "UNRESOLVED"));

if strlength(resultFile) > 0
    output = table(seed, reportedSourceCount, cleared, result.ClearRate, coverageWorst, ...
        routeLength, robot.Distance, robot.VirtualTime, robot.MeasureCount, ...
        robot.OpportunisticCount, robot.LocalizationCount, robot.ClearCount, ...
        robot.FailedClearCount, result.SafeContainmentPassed, result.UnresolvedCount, ...
        VariableNames=["seed","source_count","cleared_count", ...
        "clear_rate","worst_coverage_distance_m","base_route_length_m", ...
        "total_distance_m","virtual_time_s","measure_count", ...
        "opportunistic_measure_count","localization_measure_count", ...
        "clear_count","failed_clear_count","safe_containment_passed", ...
        "unresolved_count"]);
    writetable(output, resultFile);
end

if strlength(figureFile) > 0
    drawResult(result, figureFile, cfg);
end
end


function [points, order, bestLength] = exactSearchRoute(rho)
outer = rho * [cosd((0:60:300).'), sind((0:60:300).')];
orders = perms(1:6);
lengths = zeros(size(orders, 1), 1);
for k = 1:size(orders, 1)
    path = [0,0; outer(orders(k, :), :)];
    lengths(k) = sum(vecnorm(diff(path), 2, 2));
end
[bestLength, index] = min(lengths);
order = orders(index, :);
points = [0,0; outer(order, :)];
end


function worst = validateCoverage(points, targetRadius)
r = linspace(0, targetRadius, 241);
theta = linspace(0, 360, 721);
[rr, tt] = ndgrid(r, theta);
grid = [rr(:).*cosd(tt(:)), rr(:).*sind(tt(:))];
nearest = inf(size(grid, 1), 1);
for k = 1:size(points, 1)
    nearest = min(nearest, vecnorm(grid-points(k, :), 2, 2));
end
worst = max(nearest);
end


function state = applyMeasurement(state, point, response)
if response.Type == "no_signal"
    state.NoSignalPoints(end+1, :) = point;
elseif response.Type == "near"
    state.Status = "FOUND";
else
    state.Status = "FOUND";
    state.PositivePoints(end+1, :) = point;
    state.Bearings(end+1, 1) = response.Bearing;
    state.ObservationCount = state.ObservationCount + 1;
end
end


function state = updateGeometry(state, cfg)
state.SafePolygon = safePolygon(state.PositivePoints, state.Bearings, cfg);
[state.MecCenter, state.MecRadius] = minimumCircle(state.SafePolygon);
state.MecHistory(end+1, 1) = state.MecRadius;
end


function polygon = safePolygon(points, bearings, cfg)
limit = cfg.TargetRadius + cfg.ReceiveMax + cfg.RingRadius;
polygon = [-limit,-limit; limit,-limit; limit,limit; -limit,limit];
angles = (0:2.5:357.5).';
normals = [cosd(angles), sind(angles)];
for k = 1:size(normals, 1)
    polygon = clipHalfplane(polygon, normals(k, :), cfg.TargetRadius);
end
for i = 1:size(points, 1)
    low = deg2rad(bearings(i)-cfg.BearingError);
    high = deg2rad(bearings(i)+cfg.BearingError);
    polygon = clipHalfplane(polygon, [sin(low),-cos(low)], ...
        [sin(low),-cos(low)]*points(i, :).');
    polygon = clipHalfplane(polygon, [-sin(high),cos(high)], ...
        [-sin(high),cos(high)]*points(i, :).');
    for k = 1:3:size(normals, 1)
        normal = normals(k, :);
        polygon = clipHalfplane(polygon, normal, ...
            cfg.ReceiveMax + normal*points(i, :).');
    end
end
end


function output = clipHalfplane(polygon, normal, bound)
output = zeros(0, 2);
if isempty(polygon), return; end
for i = 1:size(polygon, 1)
    p = polygon(i, :);
    q = polygon(mod(i, size(polygon, 1))+1, :);
    pInside = normal*p.' <= bound + 1e-9;
    qInside = normal*q.' <= bound + 1e-9;
    if pInside && qInside
        output(end+1, :) = q; %#ok<AGROW>
    elseif pInside ~= qInside
        t = (bound-normal*p.') / (normal*(q-p).');
        crossPoint = p + t*(q-p);
        output(end+1, :) = crossPoint; %#ok<AGROW>
        if qInside
            output(end+1, :) = q; %#ok<AGROW>
        end
    end
end
end


function angle = usefulCrossing(state, point)
if isempty(state.SafePolygon)
    angle = 0;
    return
end
estimate = mean(state.SafePolygon, 1);
v1 = state.PositivePoints(1, :)-estimate;
v2 = point-estimate;
angle = atan2d(abs(v1(1)*v2(2)-v1(2)*v2(1)), abs(dot(v1,v2)));
end


function point = selectNextObservation(state, searchPoints, cfg)
safeSamples = boundarySamples(state.SafePolygon, 4, 60);
tight = tightSamples(safeSamples, state.PositivePoints, state.NoSignalPoints, cfg);
if isempty(tight), tight = safeSamples; end
representatives = tight(round(linspace(1, size(tight,1), min(14,size(tight,1)))), :);

firstPoint = state.PositivePoints(1, :);
e = [cosd(state.Bearings(1)), sind(state.Bearings(1))];
n = [-e(2), e(1)];
along = [600,750,900,1050];
side = [400,550,700,850];
candidates = searchPoints(2:end, :);
for a = along
    for s = side
        candidates(end+1, :) = firstPoint + a*e + s*n; %#ok<AGROW>
        candidates(end+1, :) = firstPoint + a*e - s*n; %#ok<AGROW>
    end
end
candidates = [candidates; state.MecCenter + 450*[cosd((0:45:315).'), ...
    sind((0:45:315).')]];
candidates = unique(round(candidates, 6), "rows");
used = [state.PositivePoints; state.NoSignalPoints];
unused = true(size(candidates, 1), 1);
for i = 1:size(candidates, 1)
    unused(i) = min(vecnorm(used-candidates(i,:), 2, 2)) > 1;
end
candidates = candidates(unused, :);

guaranteed = false(size(candidates, 1), 1);
approx = inf(size(candidates, 1), 1);
for i = 1:size(candidates, 1)
    d1 = vecnorm(safeSamples-firstPoint, 2, 2);
    d2 = vecnorm(safeSamples-candidates(i, :), 2, 2);
    guaranteed(i) = all(d2 <= max(cfg.ReceiveMin, d1) + 1e-6);
    if guaranteed(i)
        approx(i) = max(localizationScale(candidates(i, :), representatives, ...
            firstPoint, cfg.BearingError));
    end
end
candidates = candidates(guaranteed, :);
approx = approx(guaranteed);
if isempty(candidates)
    point = firstPoint;
    return
end
[~, order] = sort(approx);
candidates = candidates(order(1:min(12,numel(order))), :);

score = inf(size(candidates, 1), 1);
for i = 1:size(candidates, 1)
    worst = 0;
    for k = 1:size(representatives, 1)
        exactBearing = atan2d(representatives(k,2)-candidates(i,2), ...
            representatives(k,1)-candidates(i,1));
        for bearingShift = [-1,0,1]
            polygon = safePolygon([state.PositivePoints; candidates(i,:)], ...
                [state.Bearings; mod(exactBearing+bearingShift,360)], cfg);
            [~, radius] = minimumCircle(polygon);
            worst = max(worst, radius);
        end
    end
    score(i) = worst;
end
[~, best] = min(score);
point = candidates(best, :);
end


function value = localizationScale(point, sources, firstPoint, errorDeg)
v1 = firstPoint-sources;
v2 = point-sources;
r1 = vecnorm(v1, 2, 2);
r2 = vecnorm(v2, 2, 2);
crossValue = abs(v1(:,1).*v2(:,2)-v1(:,2).*v2(:,1));
dotValue = sum(v1.*v2, 2);
sinBeta = crossValue./(r1.*r2);
cosBeta = dotValue./(r1.*r2);
value = 2*tand(errorDeg)./sinBeta .* ...
    sqrt(r1.^2+r2.^2+2*r1.*r2.*abs(cosBeta));
end


function samples = boundarySamples(polygon, perEdge, limit)
samples = zeros(0, 2);
for i = 1:size(polygon, 1)
    p = polygon(i, :);
    q = polygon(mod(i,size(polygon,1))+1, :);
    t = linspace(0, 1, perEdge+1).';
    samples = [samples; p+t(1:end-1).*(q-p)]; %#ok<AGROW>
end
if size(samples, 1) > limit
    samples = samples(round(linspace(1,size(samples,1),limit)), :);
end
end


function tight = tightSamples(samples, positive, noSignal, cfg)
lower = cfg.ReceiveMin * ones(size(samples, 1), 1);
for i = 1:size(positive, 1)
    lower = max(lower, vecnorm(samples-positive(i,:), 2, 2));
end
upper = cfg.ReceiveMax * ones(size(samples, 1), 1);
for i = 1:size(noSignal, 1)
    upper = min(upper, vecnorm(samples-noSignal(i,:), 2, 2));
end
tight = samples(lower < upper-1e-8, :);
end


function [center, radius] = minimumCircle(points)
center = points(1, :);
radius = 0;
for i = 2:size(points, 1)
    if norm(points(i,:)-center) <= radius+1e-9, continue; end
    center = points(i,:);
    radius = 0;
    for j = 1:i-1
        if norm(points(j,:)-center) <= radius+1e-9, continue; end
        center = (points(i,:)+points(j,:))/2;
        radius = norm(points(i,:)-center);
        for k = 1:j-1
            if norm(points(k,:)-center) <= radius+1e-9, continue; end
            [center, radius] = circleThroughThree(points(i,:), points(j,:), points(k,:));
        end
    end
end
end


function [center, radius] = circleThroughThree(a, b, c)
M = 2*[b-a; c-a];
if abs(det(M)) < 1e-12
    pair = [a;b;c];
    distances = squareformLocal(pair);
    [~, index] = max(distances, [], "all");
    [i,j] = ind2sub([3,3], index);
    center = (pair(i,:)+pair(j,:))/2;
else
    center = (M\[dot(b,b)-dot(a,a);dot(c,c)-dot(a,a)]).';
end
radius = norm(a-center);
end


function distances = squareformLocal(points)
distances = hypot(points(:,1)-points(:,1).', points(:,2)-points(:,2).');
end


function drawResult(result, fileName, cfg)
fig = figure("Visible","off","Color","w","Position",[60,60,1650,580]);
theme(fig,"light");
layout = tiledlayout(fig,1,3,"TileSpacing","compact","Padding","compact");
t = linspace(0,2*pi,500);

ax1 = nexttile(layout);
plot(cfg.TargetRadius*cos(t),cfg.TargetRadius*sin(t),"k-","LineWidth",1.8);
hold on;
for k = 1:size(result.SearchPoints,1)
    plot(result.SearchPoints(k,1)+cfg.ReceiveMin*cos(t), ...
        result.SearchPoints(k,2)+cfg.ReceiveMin*sin(t),"Color",[0.55,0.75,0.95]);
end
plot(result.SearchPoints(:,1),result.SearchPoints(:,2),"o-", ...
    "Color",[0.05,0.35,0.70],"MarkerFaceColor","w","LineWidth",1.5);
axis equal; grid on; xlim([-1900,1900]); ylim([-1900,1900]);
title(sprintf("七点覆盖：最坏 %.2f m",result.CoverageWorstDistance));
xlabel("x / m"); ylabel("y / m");

ax2 = nexttile(layout);
plot(cfg.TargetRadius*cos(t),cfg.TargetRadius*sin(t),"k-"); hold on;
plot(result.Robot.Path(:,1),result.Robot.Path(:,2),"-","Color",[0.2,0.55,0.85]);
positions = result.SourcePosition(result.SourceExists,:);
plot(positions(:,1),positions(:,2),"p","MarkerSize",8, ...
    "MarkerFaceColor",[0.85,0.2,0.15],"MarkerEdgeColor","w");
axis equal; grid on; xlim([-1900,1900]); ylim([-1900,1900]);
title(sprintf("离线演练：清除 %d/%d",result.ClearedCount,result.SourceCount));
xlabel("x / m"); ylabel("y / m");

ax3 = nexttile(layout);
existing = find(result.SourceExists);
counts = arrayfun(@(c) result.States(c).ObservationCount, existing);
[~, index] = max(counts);
channel = existing(index);
history = result.States(channel).MecHistory;
semilogy(1:numel(history),history,"o-","LineWidth",1.8, ...
    "MarkerFaceColor",[0.15,0.55,0.25]); hold on;
yline(20,"--r","20 m"); grid on;
xlabel("有效示向次数"); ylabel("安全域 MEC 半径 / m");
title(sprintf("频道 %d 的定位收敛",channel));

set([ax1,ax2,ax3],"Color","w","XColor",[0.15,0.15,0.15], ...
    "YColor",[0.15,0.15,0.15],"GridColor",[0.8,0.8,0.8]);
exportgraphics(fig,fileName,"Resolution",220,"BackgroundColor","white");
close(fig);
end
