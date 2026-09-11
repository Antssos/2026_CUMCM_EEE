function result = problem4MixedDirection(figureFile, resultFile, seed, sourceCount, scenario, simulator)
%PROBLEM4MIXEDDIRECTION 问题4混合源的离线端到端演练。

if nargin < 1, figureFile = ""; end
if nargin < 2, resultFile = ""; end
if nargin < 3, seed = 20260911; end
if nargin < 4, sourceCount = 12; end
if nargin < 5, scenario = []; end

cfg = struct(TargetRadius=1800, QuickRingRadius=1150, ...
    GuaranteeSpacing=840, GuaranteeLimit=2800, ReceiveMin=1000, ...
    ReceiveMax=1500, BearingError=1, ClearThreshold=19, ...
    ClearGridSpacing=32, MaxOpportunityAttempts=2, Speed=5);
[quickPoints, quickLength] = quickSearchRoute(cfg.QuickRingRadius);
guaranteePoints = triangularGrid(cfg.GuaranteeSpacing, cfg.GuaranteeLimit);
guaranteeCoverage = cfg.GuaranteeSpacing/sqrt(3);
remainingGrid = guaranteePoints(vecnorm(guaranteePoints,2,2)>1e-8, :);
guaranteeRoute = nearestRoute(remainingGrid, quickPoints(end,:));
searchPoints = [quickPoints; guaranteeRoute];
searchRouteLength = sum(vecnorm(diff(searchPoints),2,2));

if nargin < 6 || isempty(simulator)
    if isempty(scenario)
        simulator = problem4OfflineSimulator(seed, sourceCount, cfg);
    else
        simulator = problem4OfflineSimulator(seed, sourceCount, cfg, scenario);
    end
end

blank = struct(Status="UNKNOWN", PositivePoints=zeros(0,2), ...
    Bearings=zeros(0,1), NoSignalPoints=zeros(0,2), ...
    SafePolygon=zeros(0,2), MecCenter=[nan,nan], MecRadius=inf, ...
    MecHistory=zeros(0,1), ObservationCount=0, ...
    OpportunityAttempts=0, OpportunityFailures=0, ...
    FailedClearPoints=zeros(0,2), ClearGridCount=0, ...
    ClearGridWorstDistance=nan);
states = repmat(blank, 20, 1);

for q = 1:size(quickPoints,1)
    [states, simulator] = scanUnknown(states, simulator, quickPoints(q,:), cfg);
    [states, simulator] = tryOpportunities(states, simulator, quickPoints(q,:), cfg);
end

for q = 1:size(guaranteeRoute,1)
    point = guaranteeRoute(q,:);
    [states, simulator] = scanUnknown(states, simulator, point, cfg);
    [states, simulator] = tryOpportunities(states, simulator, point, cfg);
end

for channel = 1:20
    if states(channel).Status == "UNKNOWN"
        states(channel).Status = "ABSENT";
    end
end

pending = find([states.Status] == "FOUND");
while ~isempty(pending)
    centers = vertcat(states(pending).MecCenter);
    [~, k] = min(vecnorm(centers-simulator.Robot.Position,2,2));
    channel = pending(k);
    if states(channel).MecRadius <= cfg.ClearThreshold
        if simulator.clear(states(channel).MecCenter, channel, cfg)
            states(channel).Status = "CLEARED";
        else
            states(channel).FailedClearPoints(end+1,:) = states(channel).MecCenter;
        end
    end
    if states(channel).Status == "FOUND"
        [states(channel), simulator] = fallbackClear( ...
            states(channel), simulator, channel, cfg);
    end
    if states(channel).Status == "FOUND"
        states(channel).Status = "UNRESOLVED";
    end
    pending = find([states.Status] == "FOUND");
end

cleared = sum([states.Status] == "CLEARED");
if simulator.HasGroundTruth
    safeContains = true(20,1);
    for channel = find(simulator.SourceExists).'
        if ~isempty(states(channel).SafePolygon)
            source = simulator.SourcePosition(channel,:);
            safeContains(channel) = inpolygon(source(1),source(2), ...
                states(channel).SafePolygon(:,1),states(channel).SafePolygon(:,2));
        end
    end
    reportedSourceCount = sourceCount;
    directionalCount = sum(simulator.SourceDirectional & simulator.SourceExists);
    clearRate = cleared/sourceCount;
    safeContainmentPassed = all(safeContains(simulator.SourceExists));
else
    reportedSourceCount = nan;
    directionalCount = nan;
    clearRate = nan;
    safeContainmentPassed = nan;
end

robot = simulator.Robot;
result = struct(Seed=seed, SourceCount=reportedSourceCount, ...
    DirectionalCount=directionalCount, ClearedCount=cleared, ...
    ClearRate=clearRate, GroundTruthAvailable=simulator.HasGroundTruth, ...
    QuickRouteLength=quickLength, ...
    GuaranteeGridPointCount=size(guaranteePoints,1), ...
    GuaranteeCoverageRadius=guaranteeCoverage, ...
    SearchRouteLength=searchRouteLength, QuickPoints=quickPoints, ...
    GuaranteePoints=guaranteePoints, SearchPoints=searchPoints, ...
    SourcePosition=simulator.SourcePosition, ...
    SourceRadius=simulator.SourceRadius, ...
    SourceExists=simulator.SourceExists, ...
    SourceDirectional=simulator.SourceDirectional, ...
    SourceDirection=simulator.SourceDirection, States=states, Robot=robot, ...
    SafeContainmentPassed=safeContainmentPassed, ...
    UnresolvedCount=sum([states.Status] == "UNRESOLVED"));

if strlength(resultFile) > 0
    output = table(seed, reportedSourceCount, directionalCount, cleared, ...
        result.ClearRate, size(guaranteePoints,1), guaranteeCoverage, ...
        searchRouteLength, robot.Distance, robot.VirtualTime, ...
        robot.MeasureCount, robot.OpportunisticCount, ...
        robot.OpportunisticFailureCount, robot.ClearCount, ...
        robot.FailedClearCount, robot.FallbackClearCount, ...
        result.SafeContainmentPassed, result.UnresolvedCount, ...
        VariableNames=["seed","source_count","directional_count", ...
        "cleared_count","clear_rate","guarantee_grid_points", ...
        "guarantee_coverage_radius_m","search_route_length_m", ...
        "total_distance_m","virtual_time_s","measure_count", ...
        "opportunistic_measure_count","opportunistic_failure_count", ...
        "clear_count","failed_clear_count","fallback_clear_count", ...
        "safe_containment_passed","unresolved_count"]);
    writetable(output, resultFile);
end

if strlength(figureFile) > 0
    drawResult(result, figureFile, cfg);
end
end


function [points, bestLength] = quickSearchRoute(rho)
outer = rho*[cosd((0:60:300).'),sind((0:60:300).')];
orders = perms(1:6);
lengths = zeros(size(orders,1),1);
for k = 1:size(orders,1)
    path = [0,0;outer(orders(k,:),:)];
    lengths(k) = sum(vecnorm(diff(path),2,2));
end
[bestLength,index] = min(lengths);
points = [0,0;outer(orders(index,:),:)];
end


function points = triangularGrid(spacing, limit)
jMax = ceil(limit/(sqrt(3)*spacing/2))+2;
iMax = ceil(limit/spacing)+jMax+2;
points = zeros(0,2);
for j = -jMax:jMax
    for i = -iMax:iMax
        point = [spacing*(i+j/2),sqrt(3)*spacing*j/2];
        if norm(point) <= limit+1e-9
            points(end+1,:) = point; %#ok<AGROW>
        end
    end
end
points = unique(round(points,9),"rows");
end


function route = nearestRoute(points, startPoint)
route = zeros(0,2);
current = startPoint;
while ~isempty(points)
    [~,index] = min(vecnorm(points-current,2,2));
    current = points(index,:);
    route(end+1,:) = current; %#ok<AGROW>
    points(index,:) = [];
end
end


function [states, simulator] = scanUnknown(states, simulator, point, cfg)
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
end


function [states, simulator] = tryOpportunities(states, simulator, point, cfg)
for channel = 1:20
    state = states(channel);
    if state.Status ~= "FOUND" || ...
            state.OpportunityAttempts >= cfg.MaxOpportunityAttempts
        continue
    end
    used = [state.PositivePoints;state.NoSignalPoints];
    if min(vecnorm(used-point,2,2)) <= 1 || usefulCrossing(state,point) < 35
        continue
    end
    response = simulator.measure(point,channel,cfg);
    state.OpportunityAttempts = state.OpportunityAttempts+1;
    simulator.Robot.OpportunisticCount = simulator.Robot.OpportunisticCount+1;
    state = applyMeasurement(state,point,response);
    if response.Type == "direction"
        state = updateGeometry(state,cfg);
    elseif response.Type == "near"
        if simulator.clear(point,channel,cfg)
            state.Status = "CLEARED";
        end
    else
        state.OpportunityFailures = state.OpportunityFailures+1;
        simulator.Robot.OpportunisticFailureCount = ...
            simulator.Robot.OpportunisticFailureCount+1;
    end
    states(channel) = state;
end
end


function state = applyMeasurement(state, point, response)
if response.Type == "no_signal"
    state.NoSignalPoints(end+1,:) = point;
elseif response.Type == "near"
    state.Status = "FOUND";
else
    state.Status = "FOUND";
    state.PositivePoints(end+1,:) = point;
    state.Bearings(end+1,1) = response.Bearing;
    state.ObservationCount = state.ObservationCount+1;
end
end


function state = updateGeometry(state, cfg)
state.SafePolygon = safePolygon(state.PositivePoints,state.Bearings,cfg);
[state.MecCenter,state.MecRadius] = minimumCircle(state.SafePolygon);
state.MecHistory(end+1,1) = state.MecRadius;
end


function polygon = safePolygon(points, bearings, cfg)
limit = cfg.TargetRadius+cfg.ReceiveMax+cfg.GuaranteeLimit;
polygon = [-limit,-limit;limit,-limit;limit,limit;-limit,limit];
angles = (0:2.5:357.5).';
normals = [cosd(angles),sind(angles)];
for k = 1:size(normals,1)
    polygon = clipHalfplane(polygon,normals(k,:),cfg.TargetRadius);
end
for i = 1:size(points,1)
    low = deg2rad(bearings(i)-cfg.BearingError);
    high = deg2rad(bearings(i)+cfg.BearingError);
    polygon = clipHalfplane(polygon,[sin(low),-cos(low)], ...
        [sin(low),-cos(low)]*points(i,:).');
    polygon = clipHalfplane(polygon,[-sin(high),cos(high)], ...
        [-sin(high),cos(high)]*points(i,:).');
    for k = 1:3:size(normals,1)
        normal = normals(k,:);
        polygon = clipHalfplane(polygon,normal, ...
            cfg.ReceiveMax+normal*points(i,:).');
    end
end
end


function output = clipHalfplane(polygon, normal, bound)
output = zeros(0,2);
if isempty(polygon), return; end
for i = 1:size(polygon,1)
    p = polygon(i,:);
    q = polygon(mod(i,size(polygon,1))+1,:);
    pInside = normal*p.' <= bound+1e-9;
    qInside = normal*q.' <= bound+1e-9;
    if pInside && qInside
        output(end+1,:) = q; %#ok<AGROW>
    elseif pInside ~= qInside
        fraction = (bound-normal*p.')/(normal*(q-p).');
        crossPoint = p+fraction*(q-p);
        output(end+1,:) = crossPoint; %#ok<AGROW>
        if qInside
            output(end+1,:) = q; %#ok<AGROW>
        end
    end
end
end


function angle = usefulCrossing(state, point)
estimate = mean(state.SafePolygon,1);
v1 = state.PositivePoints(1,:)-estimate;
v2 = point-estimate;
angle = atan2d(abs(v1(1)*v2(2)-v1(2)*v2(1)),abs(dot(v1,v2)));
end


function [state, simulator] = fallbackClear(state, simulator, channel, cfg)
points = clearGrid(state.SafePolygon,cfg.ClearGridSpacing);
state.ClearGridCount = size(points,1);
state.ClearGridWorstDistance = cfg.ClearGridSpacing/sqrt(3);
points = nearestRoute(points,simulator.Robot.Position);
for k = 1:size(points,1)
    simulator.Robot.FallbackClearCount = simulator.Robot.FallbackClearCount+1;
    if simulator.clear(points(k,:),channel,cfg)
        state.Status = "CLEARED";
        return
    end
    state.FailedClearPoints(end+1,:) = points(k,:);
end
end


function points = clearGrid(polygon, spacing)
coverRadius = spacing/sqrt(3);
low = min(polygon,[],1)-coverRadius;
high = max(polygon,[],1)+coverRadius;
jLow = floor(low(2)/(sqrt(3)*spacing/2))-2;
jHigh = ceil(high(2)/(sqrt(3)*spacing/2))+2;
points = zeros(0,2);
for j = jLow:jHigh
    iLow = floor(low(1)/spacing-j/2)-2;
    iHigh = ceil(high(1)/spacing-j/2)+2;
    for i = iLow:iHigh
        point = [spacing*(i+j/2),sqrt(3)*spacing*j/2];
        if pointPolygonDistance(point,polygon) <= coverRadius+1e-9
            points(end+1,:) = point; %#ok<AGROW>
        end
    end
end
points = unique(round(points,9),"rows");
end


function distance = pointPolygonDistance(point, polygon)
if inpolygon(point(1),point(2),polygon(:,1),polygon(:,2))
    distance = 0;
    return
end
distance = inf;
for i = 1:size(polygon,1)
    a = polygon(i,:);
    b = polygon(mod(i,size(polygon,1))+1,:);
    edge = b-a;
    t = max(0,min(1,dot(point-a,edge)/dot(edge,edge)));
    distance = min(distance,norm(point-(a+t*edge)));
end
end


function [center, radius] = minimumCircle(points)
center = points(1,:);
radius = 0;
for i = 2:size(points,1)
    if norm(points(i,:)-center) <= radius+1e-9, continue; end
    center = points(i,:);
    radius = 0;
    for j = 1:i-1
        if norm(points(j,:)-center) <= radius+1e-9, continue; end
        center = (points(i,:)+points(j,:))/2;
        radius = norm(points(i,:)-center);
        for k = 1:j-1
            if norm(points(k,:)-center) <= radius+1e-9, continue; end
            [center,radius] = circleThroughThree( ...
                points(i,:),points(j,:),points(k,:));
        end
    end
end
end


function [center, radius] = circleThroughThree(a, b, c)
M = 2*[b-a;c-a];
if abs(det(M)) < 1e-12
    pair = [a;b;c];
    distances = hypot(pair(:,1)-pair(:,1).',pair(:,2)-pair(:,2).');
    [~,index] = max(distances,[],"all");
    [i,j] = ind2sub([3,3],index);
    center = (pair(i,:)+pair(j,:))/2;
else
    center = (M\[dot(b,b)-dot(a,a);dot(c,c)-dot(a,a)]).';
end
radius = norm(a-center);
end


function drawResult(result, fileName, cfg)
fig = figure("Visible","off","Color","w","Position",[50,50,1650,580]);
theme(fig,"light");
layout = tiledlayout(fig,1,3,"TileSpacing","compact","Padding","compact");
t = linspace(0,2*pi,500);

ax1 = nexttile(layout);
plot(2300*cos(t),2300*sin(t),"--","Color",[0.35,0.35,0.35]); hold on;
plot(cfg.TargetRadius*cos(t),cfg.TargetRadius*sin(t),"k-","LineWidth",1.5);
plot(result.GuaranteePoints(:,1),result.GuaranteePoints(:,2),"o", ...
    "MarkerSize",5,"MarkerFaceColor",[0.20,0.55,0.85],"MarkerEdgeColor","w");
axis equal; grid on; xlim([-2900,2900]); ylim([-2900,2900]);
title(sprintf("方向完备网格：%d 点，覆盖半径 %.2f m", ...
    result.GuaranteeGridPointCount,result.GuaranteeCoverageRadius));
xlabel("x / m"); ylabel("y / m");

ax2 = nexttile(layout);
plot(cfg.TargetRadius*cos(t),cfg.TargetRadius*sin(t),"k-"); hold on;
plot(result.Robot.Path(:,1),result.Robot.Path(:,2),"-", ...
    "Color",[0.45,0.65,0.85]);
omni = result.SourceExists & ~result.SourceDirectional;
directed = result.SourceExists & result.SourceDirectional;
plot(result.SourcePosition(omni,1),result.SourcePosition(omni,2),"o", ...
    "MarkerFaceColor",[0.15,0.65,0.35],"MarkerEdgeColor","w");
plot(result.SourcePosition(directed,1),result.SourcePosition(directed,2),"p", ...
    "MarkerSize",9,"MarkerFaceColor",[0.90,0.30,0.18],"MarkerEdgeColor","w");
indices = find(directed);
quiver(result.SourcePosition(indices,1),result.SourcePosition(indices,2), ...
    260*cosd(result.SourceDirection(indices)),260*sind(result.SourceDirection(indices)), ...
    0,"Color",[0.75,0.15,0.10],"LineWidth",1.2);
axis equal; grid on; xlim([-2900,2900]); ylim([-2900,2900]);
title(sprintf("混合源离线演练：清除 %d/%d", ...
    result.ClearedCount,result.SourceCount));
xlabel("x / m"); ylabel("y / m");

ax3 = nexttile(layout);
values = [result.Robot.MeasureCount,result.Robot.OpportunisticCount, ...
    result.Robot.FallbackClearCount,result.Robot.FailedClearCount];
bar(values,"FaceColor",[0.20,0.55,0.80]); grid on;
xticks(1:4); xticklabels(["测量","机会复测","兜底清除","清除失败"]);
ylabel("动作次数");
title(sprintf("路程 %.1f km，虚拟时间 %.2f h", ...
    result.Robot.Distance/1000,result.Robot.VirtualTime/3600));

set([ax1,ax2,ax3],"Color","w","XColor",[0.15,0.15,0.15], ...
    "YColor",[0.15,0.15,0.15],"GridColor",[0.8,0.8,0.8]);
exportgraphics(fig,fileName,"Resolution",220,"BackgroundColor","white");
close(fig);
end
