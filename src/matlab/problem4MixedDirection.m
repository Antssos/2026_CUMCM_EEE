function result=problem4MixedDirection(figureFile,resultFile,seed,sourceCount,scenario,simulator)
%PROBLEM4MIXEDDIRECTION Certified mixed-source strategy; simulator is separate.
if nargin<1, figureFile=""; end
if nargin<2, resultFile=""; end
if nargin<3, seed=20260911; end
if nargin<4, sourceCount=12; end
if nargin<5, scenario=[]; end
cfg=struct(TargetRadius=1800,ReceiveMin=1000,ReceiveMax=1500,BearingError=1, ...
    CellSide=50,ClearRadius=19.9,Beta=.7,Gain=60,Movable=true,MoveCandidates=1, ...
    RouteMode="wide",RouteDiscount=1,OpticalRadius=50,OpticalAttempts=1, ...
    ProbeFraction=.35,ShareSine=0,DeferRadius=410,BinsDeg=3,Speed=5, ...
    MaxSourceCount=16,FallbackWidth=20,CenterProbeRadius=999.9,CenterProbeAttempts=0);
[cells,anchors]=coverageGeometry(cfg); [intervals,missing]=emptyCoverage(cells);
if nargin<6||isempty(simulator)
    if isempty(scenario), simulator=problem4OfflineSimulator(seed,sourceCount,cfg);
    else, simulator=problem4OfflineSimulator(seed,sourceCount,cfg,scenario); end
end
blank=struct(Status="UNKNOWN",PositivePoints=zeros(0,2),Bearings=zeros(0,1), ...
    NoSignalPoints=zeros(0,2),SafePolygon=zeros(0,2),MecCenter=[nan nan], ...
    MecRadius=inf,MecHistory=zeros(0,1),ObservationCount=0,DirectedCertified=false, ...
    Branches=struct('Lo',{},'Hi',{},'Polygon',{}),JointMeta=struct(), ...
    OpticalAttempts=0,FailedOpticalAttemptCount=0, ...
    CenterProbeAttempts=0,CenterProbePositiveCount=0,CenterProbeNegativeCount=0, ...
    OpportunityAttempts=0,OpportunityFailures=0, ...
    FailedClearPoints=zeros(0,2),ClearGridCount=0,ClearGridWorstDistance=nan, ...
    PairRounds=0,InferredShadowCount=0);
states=repmat(blank,20,1); unvisited=2:size(anchors,1); searchPoints=zeros(0,2);
moves=struct('Anchor',{},'Original',{},'Point',{},'RangeMargin',{},'DirectionMargin',{});
pairTrace=struct('Channel',{},'CutFraction',{},'OldWidth',{},'NewWidth',{},'Positive',{});
[states,intervals,missing]=scanStation(states,simulator,anchors(1,:),intervals,missing,cells,cfg);
searchPoints(end+1,:)=anchors(1,:);
maxSourceCountReached=false;
maxSourceCountDiscovered=discoveredSourceCount(states)>=cfg.MaxSourceCount;
while true
    maxSourceCountDiscovered=maxSourceCountDiscovered|| ...
        discoveredSourceCount(states)>=cfg.MaxSourceCount;
    if sum([states.Status]=="CLEARED")>=cfg.MaxSourceCount
        maxSourceCountReached=true;
        break
    end
    needSearch=~maxSourceCountDiscovered&&any(missing)&& ...
        any([states.Status]=="UNKNOWN")&&~isempty(unvisited);
    targets=find([states.Status]=="FOUND");
    if ~needSearch&&isempty(targets), break; end
    [kind,id,q,cert,unvisited]=nextAction(unvisited,anchors,cells,intervals,missing, ...
        simulator.Robot.Position,states,needSearch,cfg);
    if kind=="replan", continue; end
    if kind=="target"
        [states(id),new]=localize(states(id),simulator,id,cfg); pairTrace=[pairTrace,new]; %#ok<AGROW>
        p=simulator.Robot.Position;
        if needSearch&&coverageGain(intervals,missing,cells,p,cfg)>=cfg.Gain
            [states,intervals,missing]=scanStation(states,simulator,p,intervals,missing,cells,cfg);
            searchPoints(end+1,:)=p;
        end
    elseif kind=="anchor"
        [states,intervals,missing]=scanStation(states,simulator,q,intervals,missing,cells,cfg);
        searchPoints(end+1,:)=q; if ~isempty(cert), moves(end+1)=cert; end %#ok<AGROW>
    else
        break
    end
end
completionCertified=maxSourceCountReached||~any(missing)|| ...
    ~any([states.Status]=="UNKNOWN");
for ch=find([states.Status]=="UNKNOWN"), states(ch).Status="ABSENT"; end
for ch=find([states.Status]=="FOUND")
    [states(ch),new]=localize(states(ch),simulator,ch,cfg); pairTrace=[pairTrace,new]; %#ok<AGROW>
end
cleared=sum([states.Status]=="CLEARED"); robot=simulator.Robot;
if cleared>=cfg.MaxSourceCount, maxSourceCountReached=true; completionCertified=true; end
if maxSourceCountReached
    completionReason="source_count_upper_bound";
elseif ~any(missing)
    completionReason="coverage_certificate";
else
    completionReason="all_channels_resolved";
end
[reportedCount,directionalCount,rate,safePassed]=truthMetrics(simulator,states,sourceCount,cleared);
completionCertified=completionCertified&&reportedCount>=10&& ...
    cleared==reportedCount&&sum([states.Status]=="UNRESOLVED")==0;
result=struct(Seed=seed,SourceCount=reportedCount,DirectionalCount=directionalCount, ...
    ClearedCount=cleared,ClearRate=rate,GroundTruthAvailable=simulator.HasGroundTruth, ...
    QuickRouteLength=pathLength(searchPoints(1:min(7,end),:)), ...
    GuaranteeGridPointCount=size(anchors,1),GuaranteeCoverageRadius=cfg.CellSide/sqrt(2), ...
    SearchRouteLength=pathLength(searchPoints),QuickPoints=anchors(1:7,:), ...
    GuaranteePoints=anchors,SearchPoints=searchPoints,SourcePosition=simulator.SourcePosition, ...
    SourceRadius=simulator.SourceRadius,SourceExists=simulator.SourceExists, ...
    SourceDirectional=simulator.SourceDirectional,SourceDirection=simulator.SourceDirection, ...
    States=states,Robot=robot,SafeContainmentPassed=safePassed, ...
    UnresolvedCount=sum([states.Status]=="UNRESOLVED"), ...
    CompletionCertified=completionCertified,MaxSourceCountReached=maxSourceCountReached, ...
    MaxSourceCountDiscovered=maxSourceCountDiscovered, ...
    CompletionReason=completionReason, ...
    ContinuousDirectionCoverage=~any(missing),CoverageCellCount=size(cells,1), ...
    RemainingCoverageCells=sum(missing),MovedStations=moves,PairCertificates=pairTrace, ...
    OpticalTrialCount=sum([states.OpticalAttempts]), ...
    FailedOpticalAttemptCount=sum([states.FailedOpticalAttemptCount]), ...
    InferredShadowCount=sum([states.InferredShadowCount]));
if strlength(resultFile)>0, writeResult(result,resultFile); end
if strlength(figureFile)>0, drawResult(result,figureFile,cfg,cells); end
end

function [cells,anchors]=coverageGeometry(cfg)
s=cfg.CellSide; n=round(3600/s); cells=zeros(0,2);
for i=0:n-1
    for j=0:n-1
        lo=[-1800+i*s,-1800+j*s]; hi=lo+s; d=max([lo;zeros(1,2);-hi],[],1);
        if dot(d,d)>cfg.TargetRadius^2, continue; end
        q=(lo+hi)/2; r=norm(q); if r>cfg.TargetRadius, q=q*cfg.TargetRadius/r; end
        cells(end+1,:)=q; %#ok<AGROW>
    end
end
% Compact geometry-only 28-station layout (centre+5+10+12).  The independent
% convex-hull audit covers all 4192 cells with a 3.02 m inradius margin.
anchors=[0 0;522.527398519474 0;161.469846169048 496.953087304701; ...
 -422.733545428785 307.133898768499;-422.733545428785 -307.133898768499; ...
 161.469846169048 -496.953087304701;1146.134637843936 702.033967838003; ...
 514.597186953974 1241.638447875660;-313.498898837323 1306.979242563480; ...
 -1021.849060708427 873.098389182643;-1339.887612761067 105.723626656821; ...
 -1146.134637843936 -702.033967838003;-514.597186953974 -1241.638447875660; ...
 313.498898837322 -1306.979242563480;1021.849060708427 -873.098389182644; ...
 1339.887612761067 -105.723626656821;1710.677493892871 834.430962310525; ...
 1064.274686238262 1577.977158011646;132.700335881225 1898.705648548788; ...
 -834.430962310525 1710.677493892871;-1577.977158011646 1064.274686238263; ...
 -1898.705648548788 132.700335881225;-1710.677493892871 -834.430962310525; ...
 -1064.274686238264 -1577.977158011645;-132.700335881226 -1898.705648548788; ...
 834.430962310525 -1710.677493892871;1577.977158011646 -1064.274686238262; ...
 1898.705648548788 -132.700335881226];
[I,M]=emptyCoverage(cells); for p=anchors.', [I,M]=addCoverage(I,M,cells,p.',cfg); end
assert(~any(M),"Q4 layout lacks continuous direction coverage");
end

function count=discoveredSourceCount(states)
count=sum([states.Status]=="FOUND"|[states.Status]=="CLEARED");
end

function [intervals,missing]=emptyCoverage(cells)
intervals=repmat({zeros(0,2)},size(cells,1),1); missing=true(size(cells,1),1);
end

function [states,intervals,missing]=scanStation(states,simulator,p,intervals,missing,cells,cfg)
for ch=find([states.Status]=="UNKNOWN")
    [states(ch),~]=measure(states(ch),simulator,p,ch,cfg);
    if discoveredSourceCount(states)>=cfg.MaxSourceCount, break; end
end
[intervals,missing]=addCoverage(intervals,missing,cells,p,cfg);
for ch=find([states.Status]=="FOUND")
    st=states(ch); if st.MecRadius<=cfg.ClearRadius||any(vecnorm(st.PositivePoints-p,2,2)<80), continue; end
    a=st.MecCenter-st.PositivePoints(end,:); b=st.MecCenter-p;
    sine=abs(a(1)*b(2)-a(2)*b(1))/max(norm(a)*norm(b),eps);
    if (sine>=cfg.ShareSine||norm(p-st.MecCenter)<st.MecRadius) ...
            && max(vecnorm(st.SafePolygon-p,2,2))<cfg.ReceiveMax
        simulator.Robot.OpportunisticCount=simulator.Robot.OpportunisticCount+1;
        [states(ch),type]=measure(st,simulator,p,ch,cfg);
        if type=="no_signal"
            states(ch).OpportunityFailures=states(ch).OpportunityFailures+1;
            simulator.Robot.OpportunisticFailureCount=simulator.Robot.OpportunisticFailureCount+1;
        end
    end
end
end

function [intervals,missing]=addCoverage(intervals,missing,cells,p,cfg)
for i=find(missing).'
    arcs=contribution(cells(i,:),p,cfg); if isempty(arcs), continue; end
    intervals{i}=mergeArcs([intervals{i};arcs]);
    if sum(diff(intervals{i},1,2))>=2*pi-1e-10, missing(i)=false; end
end
end

function gain=coverageGain(intervals,missing,cells,p,cfg)
gain=0;
for i=find(missing).'
    arcs=contribution(cells(i,:),p,cfg); if isempty(arcs), continue; end
    gain=gain+sum(diff(mergeArcs([intervals{i};arcs]),1,2))-sum(diff(intervals{i},1,2));
end
gain=gain/(2*pi)*(cfg.CellSide/100)^2;
end

function arcs=contribution(z,p,cfg)
d=cfg.CellSide/sqrt(2); r=norm(p-z); arcs=zeros(0,2);
if r<=d+1e-5||r>1000-d-1e-5, return; end
phi=mod(atan2(p(2)-z(2),p(1)-z(1)),2*pi); h=acos((d+1e-5)/r); a=phi-h; b=phi+h;
if a<0, arcs=[0 b;a+2*pi 2*pi]; elseif b>2*pi, arcs=[0 b-2*pi;a 2*pi]; else, arcs=[a b]; end
end

function out=mergeArcs(arcs)
if isempty(arcs), out=arcs; return; end
arcs=sortrows(arcs,1); out=arcs(1,:);
for a=arcs(2:end,:).'
    if a(1)>out(end,2)+1e-13, out(end+1,:)=a.'; else, out(end,2)=max(out(end,2),a(2)); end %#ok<AGROW>
end
end

function out=complement(arcs)
arcs=mergeArcs(arcs); out=zeros(0,2); last=0;
for a=arcs.'
    if a(1)>last+1e-13, out(end+1,:)=[last a(1)]; end %#ok<AGROW>
    last=max(last,a(2));
end
if last<2*pi-1e-13, out(end+1,:)=[last 2*pi]; end
end

function [kind,id,q,cert,unvisited]=nextAction(unvisited,anchors,cells,intervals,missing,current,states,needSearch,cfg)
kind=""; id=[]; q=[]; cert=[];
targets=find([states.Status]=="FOUND");
if needSearch, targets=targets([states(targets).MecRadius]<=cfg.DeferRadius); else, unvisited=[]; end
points=[anchors(unvisited,:);targetCenters(states,targets)];
if isempty(points), return; end
[base,best]=vtimeRoute(current,points,cfg.RouteMode,cfg.RouteDiscount);
nAnchors=numel(unvisited); first=base(1);
if first<=nAnchors, kind="anchor"; id=unvisited(first); q=points(first,:);
else, kind="target"; id=targets(first-nAnchors); q=points(first,:); end
if ~cfg.Movable||nAnchors==0
    if kind=="anchor", unvisited(unvisited==id)=[]; end
    return
end
anchorOrder=base(base<=nAnchors); anchorOrder=anchorOrder(1:min(cfg.MoveCandidates,end));
R=1000-cfg.CellSide/sqrt(2)-1e-5;
for taskIndex=anchorOrder
    candidate=unvisited(taskIndex);
    [centers,planes,records]=requiredConstraints(candidate,unvisited,anchors,cells,intervals,missing,cfg);
    if isempty(records)
        unvisited(unvisited==candidate)=[]; kind="replan"; id=[]; q=[]; cert=[]; return
    end
    if any(distanceMatrix(centers,anchors(candidate,:))>R+1e-6) ...
            || any(planes(:,1:2)*anchors(candidate,:).'<planes(:,3)-1e-6)
        error("Original Q4 station lacks its claimed coverage certificate");
    end
    goals=current; successor=find(base==taskIndex,1)+1;
    if successor<=numel(base)
        goal=points(base(successor),:); goals=[goals;goal;(current+goal)/2]; %#ok<AGROW>
    end
    if ~isempty(targets)
        [~,near]=sort(vecnorm(targetCenters(states,targets)-anchors(candidate,:),2,2));
        goals=[goals;targetCenters(states,targets(near(1:min(2,end))))]; %#ok<AGROW>
    end
    for i=1:size(goals,1)
        point=projectCertified(anchors(candidate,:),goals(i,:),centers,planes,R);
        modified=points; modified(taskIndex,:)=point; rest=setdiff(1:size(points,1),taskIndex,"stable");
        [~,tail]=vtimeRoute(point,modified(rest,:),"standard",cfg.RouteDiscount);
        score=norm(point-current)+cfg.RouteDiscount*tail;
        if score<best-1e-7
            best=score; kind="anchor"; id=candidate; q=point;
            rangeMargin=min([R-distanceMatrix(centers,q);R]);
            directionMargin=min([planes(:,1:2)*q.'-planes(:,3);R]);
            cert=struct(Anchor=id,Original=anchors(id,:),Point=q,RangeMargin=rangeMargin,DirectionMargin=directionMargin);
        end
    end
end
if kind=="anchor", unvisited(unvisited==id)=[]; end
end

function points=targetCenters(states,targets)
if isempty(targets), points=zeros(0,2); else, points=vertcat(states(targets).MecCenter); end
end

function [centers,planes,records]=requiredConstraints(k,remaining,anchors,cells,intervals,missing,cfg)
centers=zeros(0,2); planes=zeros(0,3); records=[]; d=cfg.CellSide/sqrt(2);
for i=find(missing).'
    own=contribution(cells(i,:),anchors(k,:),cfg); if isempty(own), continue; end
    covered=intervals{i};
    for j=setdiff(remaining,k), covered=[covered;contribution(cells(i,:),anchors(j,:),cfg)]; end %#ok<AGROW>
    arcs=complement(covered); if isempty(arcs), continue; end
    centers(end+1,:)=cells(i,:); records(end+1)=i; %#ok<AGROW>
    for arc=arcs.'
        if diff(arc)>=pi, error("Required Q4 arc cannot fit one station"); end
        for a=arc.'
            n=[cos(a),sin(a)]; planes(end+1,:)=[n,dot(n,cells(i,:))+d+1e-5]; %#ok<AGROW>
        end
    end
end
end

function q=projectCertified(origin,goal,centers,planes,R)
v=goal-origin; aa=dot(v,v); t=1; if aa<eps, q=origin; return; end
for z=centers.'
    d=origin-z.'; b=dot(d,v); slack=R^2-dot(d,d);
    t=min(t,max(0,(-b+sqrt(max(0,b^2+aa*slack)))/aa));
end
for h=planes.'
    slack=dot(h(1:2),origin)-h(3); step=dot(h(1:2),v);
    if step<0, t=min(t,max(0,slack/-step)); end
end
q=origin+max(0,t-1e-9)*v;
end

function [state,trace]=localize(state,simulator,ch,cfg)
trace=struct('Channel',{},'CutFraction',{},'OldWidth',{},'NewWidth',{},'Positive',{});
while state.Status=="FOUND"
    if state.MecRadius<=cfg.ClearRadius
        if simulator.clear(state.MecCenter,ch,cfg), state.Status="CLEARED"; else, state.Status="UNRESOLVED"; end
        break
    end
    if state.MecRadius<=cfg.OpticalRadius&&state.OpticalAttempts<cfg.OpticalAttempts
        state.OpticalAttempts=state.OpticalAttempts+1;
        if simulator.clear(state.MecCenter,ch,cfg), state.Status="CLEARED"; break; end
        state.FailedOpticalAttemptCount=state.FailedOpticalAttemptCount+1;
        state.FailedClearPoints(end+1,:)=state.MecCenter;
    end
    % When the enclosing circle is strictly inside the minimum reception
    % radius, a no-signal response cannot be caused by range.  One centre
    % query therefore either gives an efficient additional bearing for an
    % omni source, or safely classifies the response as directional shadow
    % before the existing certified pair localizer takes over.
    if state.MecRadius<=cfg.CenterProbeRadius && ...
            state.CenterProbeAttempts<cfg.CenterProbeAttempts && ...
            ~state.DirectedCertified
        state.CenterProbeAttempts=state.CenterProbeAttempts+1;
        [state,centerType]=measure(state,simulator,state.MecCenter,ch,cfg);
        if centerType=="no_signal"
            state.CenterProbeNegativeCount=state.CenterProbeNegativeCount+1;
            state.DirectedCertified=true;
        else
            state.CenterProbePositiveCount=state.CenterProbePositiveCount+1;
        end
        if state.Status~="FOUND", break; end
        continue
    end
    [anchor,u,v,bounds]=bestFrame(state); width=bounds(2)-bounds(1);
    if width<=cfg.FallbackWidth
        points=opticalCover(anchor,u,v,bounds,cfg.ClearRadius); state.ClearGridCount=size(points,1);
        state.ClearGridWorstDistance=cfg.ClearRadius;
        [~,order]=sort(vecnorm(points-simulator.Robot.Position,2,2));
        for p=points(order,:).'
            simulator.Robot.FallbackClearCount=simulator.Robot.FallbackClearCount+1;
            if simulator.clear(p.',ch,cfg), state.Status="CLEARED"; break; end
            state.FailedClearPoints(end+1,:)=p.';
        end
        if state.Status=="FOUND", state.Status="UNRESOLVED"; end
        break
    end
    [cut,probes,bound,fraction]=choosePair(state,simulator.Robot.Position,anchor,u,v,bounds,cfg);
    if bound>=999.9, error("Q4 pair lost its reception certificate"); end
    order=1:2;
    if state.DirectedCertified&&~isempty(state.Branches)
        cost=vecnorm(probes-simulator.Robot.Position,2,2)/cfg.Speed;
        for i=1:2, cost(i)=cost(i)+(1-q4JointFeasibleSet("visibleProbability",probes(i,:),state.Branches))*(norm(diff(probes))/cfg.Speed+5); end
        [~,order]=sort(cost);
    else, [~,order]=sort(vecnorm(probes-simulator.Robot.Position,2,2)); end
    positive=false;
    directionOnly=~isempty(state.Branches)&&isfield(state.JointMeta,"Active")&& ...
        state.JointMeta.Active&&isfield(state.JointMeta,"OmniPossible")&& ...
        ~state.JointMeta.OmniPossible;
    for i=order(:).'
        if directionOnly&&q4JointFeasibleSet("shadow",probes(i,:),state.Branches)
            type="no_signal"; state.InferredShadowCount=state.InferredShadowCount+1;
        else
            [state,type]=measure(state,simulator,probes(i,:),ch,cfg);
        end
        if type~="no_signal", positive=true; break; end
    end
    oldWidth=width; state.PairRounds=state.PairRounds+1;
    if ~positive
        state.SafePolygon=clip(state.SafePolygon,u,dot(u,anchor)+cut+1e-7); state=refreshMec(state);
    end
    if state.Status=="FOUND"
        [~,~,~,newBounds]=bestFrame(state); newWidth=newBounds(2)-newBounds(1);
        if newWidth>max(max(fraction,1-fraction)*oldWidth,3.8)+2e-3
            error("Q4 biased pair contraction failed: %.6g -> %.6g",oldWidth,newWidth);
        end
        trace(end+1)=struct(Channel=ch,CutFraction=fraction,OldWidth=oldWidth,NewWidth=newWidth,Positive=positive); %#ok<AGROW>
    end
    if state.PairRounds>24, state.Status="UNRESOLVED"; end
end
end

function [cut,probes,bound,fraction]=choosePair(state,current,anchor,u,v,b,cfg)
slope=tan(deg2rad(cfg.BearingError)); ratios=[]; near=false;
for g=state.SafePolygon.'
    d=g.'-anchor; x=dot(d,u); y=dot(d,v);
    if x<=1e-6, near=true; else, ratios(end+1)=y/x; end %#ok<AGROW>
end
if near||isempty(ratios), lo=-slope-1e-9; hi=slope+1e-9;
else, lo=max(-slope,min(ratios))-1e-9; hi=min(slope,max(ratios))+1e-9; end
best=[];
for f=[cfg.ProbeFraction,1-cfg.ProbeFraction]
    a=b(1)+f*(b(2)-b(1)); P=anchor+a*u+a*[lo;hi]*v;
    far=max(distanceMatrix(P,state.SafePolygon),[],"all"); item=[min(vecnorm(P-current,2,2)),a,far,f];
    if far<999.9&&(isempty(best)||item(1)<best(1)), best=item; probes=P; end
end
if isempty(best)
    fraction=.5; cut=mean(b(1:2)); probes=anchor+cut*u+cut*[lo;hi]*v;
    bound=max(distanceMatrix(probes,state.SafePolygon),[],"all");
else, cut=best(2); bound=best(3); fraction=best(4); end
end

function points=opticalCover(anchor,u,v,b,r)
width=b(2)-b(1); height=2*sqrt(max(0,r^2-(width/2)^2)); n=max(1,ceil((b(4)-b(3))/height));
y=b(3)+((1:n)-.5)'*(b(4)-b(3))/n; points=anchor+mean(b(1:2))*u+y*v;
end

function [anchor,u,v,bestBounds]=bestFrame(state)
best=inf;
for i=1:size(state.PositivePoints,1)
    anchor=state.PositivePoints(i,:); u=[cosd(state.Bearings(i)),sind(state.Bearings(i))]; v=[-u(2),u(1)];
    d=state.SafePolygon-anchor; b=[min(d*u.'),max(d*u.'),min(d*v.'),max(d*v.')];
    if b(2)-b(1)<best, best=b(2)-b(1); bestAnchor=anchor; bestU=u; bestV=v; bestBounds=b; end
end
anchor=bestAnchor; u=bestU; v=bestV;
end

function [state,type]=measure(state,simulator,p,ch,cfg)
reply=simulator.measure(p,ch,cfg); type=reply.Type;
if type=="no_signal"
    state.NoSignalPoints(end+1,:)=p;
elseif type=="near"
    state.Status="FOUND"; if simulator.clear(p,ch,cfg), state.Status="CLEARED"; end
else
    state.Status="FOUND"; state.PositivePoints(end+1,:)=p; state.Bearings(end+1)=reply.Bearing;
    state.ObservationCount=state.ObservationCount+1;
end
if state.Status=="FOUND"&&~isempty(state.PositivePoints), state=refresh(state,cfg); end
end

function state=refresh(state,cfg)
P=state.SafePolygon;
if isempty(P), P=diskPolygon([0 0],cfg.TargetRadius,2.5); end
for i=1:size(state.PositivePoints,1)
    p=state.PositivePoints(i,:); lo=deg2rad(state.Bearings(i)-cfg.BearingError); hi=deg2rad(state.Bearings(i)+cfg.BearingError);
    P=clip(P,[sin(lo),-cos(lo)],[sin(lo),-cos(lo)]*p.');
    P=clip(P,[-sin(hi),cos(hi)],[-sin(hi),cos(hi)]*p.');
    P=intersectDisk(P,p,cfg.ReceiveMax,5);
end
[P,branches,meta]=q4JointFeasibleSet("update",P,state.PositivePoints,state.NoSignalPoints,cfg.BinsDeg);
state.SafePolygon=P; state.Branches=branches; state.JointMeta=meta;
if meta.Active&&~meta.OmniPossible, state.DirectedCertified=true; end
state=refreshMec(state);
end

function state=refreshMec(state)
if isempty(state.SafePolygon), error("Q4 feasible region became empty"); end
[state.MecCenter,state.MecRadius]=minimumEnclosingCircle2D(state.SafePolygon); state.MecHistory(end+1)=state.MecRadius;
end
function P=intersectDisk(P,c,r,step)
a=(0:step:360-step).'; n=[cosd(a),sind(a)];
for k=1:size(n,1), P=clip(P,n(k,:),dot(n(k,:),c)+r/cosd(step/2)); end
end
function P=diskPolygon(c,r,step)
a=(0:step:360-step).'; P=c+r/cosd(step/2)*[cosd(a),sind(a)];
end
function out=clip(P,n,b)
out=zeros(0,2); m=size(P,1); if m==0, return; end
for i=1:m
    p=P(i,:); q=P(mod(i,m)+1,:); ip=dot(n,p)<=b+1e-9; iq=dot(n,q)<=b+1e-9;
    if ip~=iq, out(end+1,:)=p+(b-dot(n,p))/dot(n,q-p)*(q-p); end %#ok<AGROW>
    if iq, out(end+1,:)=q; end %#ok<AGROW>
end
end

function [count,directional,rate,passed]=truthMetrics(simulator,states,sourceCount,cleared)
if ~simulator.HasGroundTruth
    count=sum([states.Status]=="CLEARED"|[states.Status]=="UNRESOLVED");
    directional=nan; rate=cleared/max(count,1); passed=nan; return
end
ok=true(20,1);
for ch=find(simulator.SourceExists).'
    P=states(ch).SafePolygon; g=simulator.SourcePosition(ch,:);
    ok(ch)=states(ch).Status=="CLEARED"||(~isempty(P)&&inpolygon(g(1),g(2),P(:,1),P(:,2)));
end
count=sourceCount; directional=sum(simulator.SourceDirectional&simulator.SourceExists); rate=cleared/sourceCount; passed=all(ok(simulator.SourceExists));
end
function d=pathLength(P), d=sum(vecnorm(diff(P),2,2)); end
function D=distanceMatrix(A,B)
if isempty(A)||isempty(B), D=zeros(size(A,1),size(B,1)); return; end
D=sqrt((A(:,1)-B(:,1).').^2+(A(:,2)-B(:,2).').^2);
end

function writeResult(r,file)
T=table(r.Seed,r.SourceCount,r.DirectionalCount,r.ClearedCount,r.ClearRate, ...
    r.GuaranteeGridPointCount,r.GuaranteeCoverageRadius,r.SearchRouteLength, ...
    r.Robot.Distance,r.Robot.VirtualTime,r.Robot.MeasureCount,r.Robot.OpportunisticCount, ...
    r.Robot.OpportunisticFailureCount,r.Robot.ClearCount,r.Robot.FailedClearCount, ...
    r.Robot.FallbackClearCount,r.SafeContainmentPassed,r.UnresolvedCount, ...
    r.CompletionCertified,r.MaxSourceCountReached,r.MaxSourceCountDiscovered, ...
    r.CompletionReason, ...
    r.RemainingCoverageCells,r.OpticalTrialCount,r.FailedOpticalAttemptCount, ...
    VariableNames=["seed","source_count","directional_count","cleared_count", ...
    "clear_rate","guarantee_station_count","coverage_cell_radius_m", ...
    "search_route_length_m","total_distance_m","virtual_time_s","measure_count", ...
    "opportunistic_measure_count","opportunistic_failure_count","clear_count", ...
    "failed_clear_count","fallback_clear_count","safe_containment_passed", ...
    "unresolved_count","completion_certified","max_source_count_reached", ...
    "max_source_count_discovered","completion_reason","remaining_cells","optical_trials", ...
    "failed_optical_attempts"]); writetable(T,file);
end

function drawResult(r,file,cfg,cells)
f=figure(Visible="off",Color="w",Position=[50 50 1500 520]); theme(f,"light"); tiledlayout(1,3); t=linspace(0,2*pi,500);
nexttile; plot(cfg.TargetRadius*cos(t),cfg.TargetRadius*sin(t),'k-'); hold on; scatter(cells(:,1),cells(:,2),3,[.88 .88 .88],'filled');
plot(r.GuaranteePoints(:,1),r.GuaranteePoints(:,2),'o','MarkerSize',4); plot(r.SearchPoints(:,1),r.SearchPoints(:,2),'-'); axis equal; grid on; title('29-station continuous certificate');
nexttile; plot(cfg.TargetRadius*cos(t),cfg.TargetRadius*sin(t),'k-'); hold on; plot(r.Robot.Path(:,1),r.Robot.Path(:,2),'-');
if r.GroundTruthAvailable, plot(r.SourcePosition(r.SourceExists,1),r.SourcePosition(r.SourceExists,2),'r.','MarkerSize',15); end
axis equal; grid on; title(sprintf('cleared %d/%g',r.ClearedCount,r.SourceCount));
nexttile; bar([r.Robot.MeasureCount,r.Robot.ClearCount,r.Robot.FailedClearCount,r.Robot.FallbackClearCount]); grid on;
xticklabels(["measure","success","failed","cover"]); title(sprintf('virtual %.1f min',r.Robot.VirtualTime/60));
exportgraphics(f,file,Resolution=220,BackgroundColor='white'); close(f);
end
