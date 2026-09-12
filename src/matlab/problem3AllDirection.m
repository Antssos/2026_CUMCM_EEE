function result = problem3AllDirection(figureFile,resultFile,seed,sourceCount,simulator,cfgOverride)
%PROBLEM3ALLDIRECTION Certified Q3 strategy; simulator is injected separately.
if nargin<1, figureFile=""; end
if nargin<2, resultFile=""; end
if nargin<3, seed=20260911; end
if nargin<4, sourceCount=12; end
cfg=struct(TargetRadius=1800,ReceiveMin=1000,ReceiveMax=1500,BearingError=1, ...
    CellSide=100,ClearRadius=19.9,GainArea=5e5,Beta=.8,Movable=true, ...
    RouteMode="multistart",RouteDiscount=1,OpticalRadius=80, ...
    OpticalAttempts=2,ShareSine=.12,ProjectedClear=true,AnchorRadius=1300, ...
    Speed=5,MinSourceCount=10,MaxSourceCount=16);
if nargin>=6 && ~isempty(cfgOverride)
    names=fieldnames(cfgOverride);
    for k=1:numel(names), cfg.(names{k})=cfgOverride.(names{k}); end
end
[cells,anchors]=coverageGeometry(cfg);
if nargin<5||isempty(simulator), simulator=problem3OfflineSimulator(seed,sourceCount,cfg); end
blank=struct(Status="UNKNOWN",PositivePoints=zeros(0,2),Bearings=zeros(0,1), ...
    NoSignalPoints=zeros(0,2),SafePolygon=zeros(0,2),MecCenter=[nan nan], ...
    MecRadius=inf,MecHistory=zeros(0,1),ObservationCount=0, ...
    OpticalAttempts=0,FailedOpticalAttemptCount=0, ...
    OpticalReferenceRadius=inf,ContractionCount=0);
states=repmat(blank,20,1); missing=true(size(cells,1),1); unvisited=2:7;
searchPoints=zeros(0,2); moves=struct('Anchor',{},'Original',{},'Point',{},'Margin',{});
contractions=struct('Channel',{},'Before',{},'After',{},'Bound',{},'Query',{});
[states,missing]=scanStation(states,simulator,anchors(1,:),missing,cells,cfg);
searchPoints(end+1,:)=anchors(1,:);
maxSourceCountReached=false;
while true
    if sum([states.Status]=="CLEARED")>=cfg.MaxSourceCount
        maxSourceCountReached=true;
        break
    end
    needSearch=any(missing)&&any([states.Status]=="UNKNOWN")&&~isempty(unvisited);
    targets=find([states.Status]=="FOUND");
    if ~needSearch&&isempty(targets), break; end
    if needSearch, unvisited=pruneStations(unvisited,anchors,cells,missing,cfg); end
    [kind,id,q,certificate,unvisited]=nextAction(unvisited,anchors,cells,missing, ...
        simulator.Robot.Position,states,needSearch,cfg);
    if kind=="target"
        [states(id),new]=localize(states(id),simulator,id,cfg);
        contractions=[contractions,new]; %#ok<AGROW>
        p=simulator.Robot.Position;
        gainArea=cfg.CellSide^2*sum(missing&distanceMatrix(cells,p)<=1000-cfg.CellSide/sqrt(2)-1e-5);
        if needSearch&&gainArea>=cfg.GainArea
            [states,missing]=scanStation(states,simulator,p,missing,cells,cfg);
            searchPoints(end+1,:)=p;
        end
    elseif kind=="anchor"
        [states,missing]=scanStation(states,simulator,q,missing,cells,cfg);
        searchPoints(end+1,:)=q;
        if ~isempty(certificate), moves(end+1)=certificate; end %#ok<AGROW>
    else
        break
    end
end
coverageCertified=~any(missing);
completionCertified=maxSourceCountReached||coverageCertified|| ...
    ~any([states.Status]=="UNKNOWN");
for ch=find([states.Status]=="UNKNOWN"), states(ch).Status="ABSENT"; end
for ch=find([states.Status]=="FOUND")
    while states(ch).Status=="FOUND"
        [states(ch),new]=localize(states(ch),simulator,ch,cfg);
        contractions=[contractions,new]; %#ok<AGROW>
    end
end
cleared=sum([states.Status]=="CLEARED"); robot=simulator.Robot;
if cleared>=cfg.MaxSourceCount, maxSourceCountReached=true; completionCertified=true; end
completionCertified=completionCertified&&cleared>=cfg.MinSourceCount&& ...
    ~any([states.Status]=="FOUND")&&~any([states.Status]=="UNRESOLVED");
if maxSourceCountReached
    completionReason="source_count_upper_bound";
elseif cleared<cfg.MinSourceCount
    completionReason="below_source_count_lower_bound";
elseif ~any(missing)
    completionReason="coverage_certificate";
else
    completionReason="all_channels_resolved";
end
[reportedCount,clearRate,safePassed]=truthMetrics(simulator,states,sourceCount,cleared);
coverageWorst=max(min(distanceMatrix(cells,searchPoints),[],2))+cfg.CellSide/sqrt(2);
result=struct(Seed=seed,SourceCount=reportedCount,ClearedCount=cleared,ClearRate=clearRate, ...
    GroundTruthAvailable=simulator.HasGroundTruth,CoverageWorstDistance=coverageWorst, ...
    SearchRouteLength=pathLength(searchPoints),SearchRouteOrder=(1:size(searchPoints,1)).', ...
    SearchPoints=searchPoints,SourcePosition=simulator.SourcePosition, ...
    SourceRadius=simulator.SourceRadius,SourceExists=simulator.SourceExists, ...
    States=states,Robot=robot,SafeContainmentPassed=safePassed, ...
    UnresolvedCount=sum([states.Status]=="UNRESOLVED"), ...
    CompletionCertified=completionCertified,MaxSourceCountReached=maxSourceCountReached, ...
    CompletionReason=completionReason, ...
    CoverageCellCount=size(cells,1),RemainingCoverageCells=sum(missing), ...
    MovedStations=moves,ContractionCertificates=contractions, ...
    OpticalTrialCount=sum([states.OpticalAttempts]), ...
    FailedOpticalAttemptCount=sum([states.FailedOpticalAttemptCount]));
if strlength(resultFile)>0, writeResult(result,resultFile); end
if strlength(figureFile)>0, drawResult(result,figureFile,cfg,cells); end
end

function [cells,anchors]=coverageGeometry(cfg)
s=cfg.CellSide; cells=zeros(0,2);
gridCount=ceil(2*cfg.TargetRadius/s);
for i=0:gridCount-1
    for j=0:gridCount-1
        lo=[-1800+i*s,-1800+j*s]; hi=lo+s;
        d=max([lo;zeros(1,2);-hi],[],1);
        if dot(d,d)>cfg.TargetRadius^2, continue; end
        q=(lo+hi)/2; r=norm(q); if r>cfg.TargetRadius, q=q*cfg.TargetRadius/r; end
        cells(end+1,:)=q; %#ok<AGROW>
    end
end
rho=cfg.AnchorRadius; a=(0:60:300).'; anchors=[0 0;rho*cosd(a),rho*sind(a)];
assert(all(min(distanceMatrix(cells,anchors),[],2)+s/sqrt(2)<1000), ...
    "Q3 fallback layout lacks a coverage certificate");
end

function [states,missing]=scanStation(states,simulator,p,missing,cells,cfg)
for ch=find([states.Status]=="UNKNOWN"), [states(ch),~]=measure(states(ch),simulator,p,ch,cfg); end
missing(distanceMatrix(cells,p)<=1000-cfg.CellSide/sqrt(2)-1e-5)=false;
for ch=find([states.Status]=="FOUND")
    st=states(ch);
    if st.MecRadius<=cfg.ClearRadius||any(vecnorm(st.PositivePoints-p,2,2)<80), continue; end
    a=st.MecCenter-st.PositivePoints(end,:); b=st.MecCenter-p;
    sine=abs(a(1)*b(2)-a(2)*b(1))/max(norm(a)*norm(b),eps);
    if (sine>=cfg.ShareSine||norm(p-st.MecCenter)<st.MecRadius) ...
            && max(vecnorm(st.SafePolygon-p,2,2))<cfg.ReceiveMax
        simulator.Robot.OpportunisticCount=simulator.Robot.OpportunisticCount+1;
        [states(ch),~]=measure(st,simulator,p,ch,cfg);
    end
end
end

function unvisited=pruneStations(unvisited,anchors,cells,missing,cfg)
R=1000-cfg.CellSide/sqrt(2)-1e-5;
while numel(unvisited)>1
    cover=false(numel(missing),numel(unvisited));
    for j=1:numel(unvisited), cover(:,j)=missing&distanceMatrix(cells,anchors(unvisited(j),:))<=R; end
    redundant=[];
    for j=1:numel(unvisited)
        if all(~missing|any(cover(:,setdiff(1:numel(unvisited),j)),2)), redundant=j; break; end
    end
    if isempty(redundant), break; end
    unvisited(redundant)=[];
end
end

function [kind,id,q,cert,unvisited]=nextAction(unvisited,anchors,cells,missing,current,states,needSearch,cfg)
kind=""; id=[]; q=[]; cert=[]; targets=find([states.Status]=="FOUND");
anchorIds=unvisited; if ~needSearch, anchorIds=[]; end
points=[anchors(anchorIds,:);targetCenters(states,targets)];
if isempty(points), return; end
[base,best]=vtimeRoute(current,points,cfg.RouteMode,cfg.RouteDiscount);
nAnchors=numel(anchorIds); first=base(1);
if first<=nAnchors, kind="anchor"; id=anchorIds(first); q=points(first,:);
else, kind="target"; id=targets(first-nAnchors); q=points(first,:); end
if ~cfg.Movable||isempty(anchorIds), return; end
R=1000-cfg.CellSide/sqrt(2)-1e-5;
for candidate=anchorIds
    others=setdiff(unvisited,candidate); essential=missing;
    if ~isempty(others)
        otherCover=false(size(missing));
        for j=others, otherCover=otherCover|distanceMatrix(cells,anchors(j,:))<=R; end
        essential=missing&~otherCover;
    end
    taskIndex=find(anchorIds==candidate,1); goals=current;
    if ~isempty(targets)
        targetPoints=targetCenters(states,targets);
        goals=[goals;targetPoints;(current+targetPoints)/2]; %#ok<AGROW>
    end
    successor=find(base==taskIndex,1)+1;
    if successor<=numel(base), goals=[goals;points(base(successor),:)]; end %#ok<AGROW>
    for g=1:size(goals,1)
        point=projectSegment(anchors(candidate,:),goals(g,:),cells(essential,:),R);
        modified=points; modified(taskIndex,:)=point; rest=setdiff(1:size(points,1),taskIndex,"stable");
        [~,tail]=vtimeRoute(point,modified(rest,:),"standard",cfg.RouteDiscount);
        score=norm(point-current)+cfg.RouteDiscount*tail;
        if score<best-1e-7
            margin=min([R-distanceMatrix(cells(essential,:),point);R]); best=score;
            kind="anchor"; id=candidate; q=point;
            cert=struct(Anchor=id,Original=anchors(id,:),Point=q,Margin=margin);
        end
    end
end
if kind=="anchor", unvisited(unvisited==id)=[]; end
end

function points=targetCenters(states,targets)
if isempty(targets), points=zeros(0,2); else, points=vertcat(states(targets).MecCenter); end
end

function q=projectSegment(origin,goal,centers,R)
v=goal-origin; aa=dot(v,v); t=1;
if aa<eps||isempty(centers), q=goal; return; end
for z=centers.'
    d=origin-z.'; b=dot(d,v); slack=R^2-dot(d,d);
    t=min(t,max(0,(-b+sqrt(max(0,b^2+aa*slack)))/aa));
end
q=origin+max(0,t-1e-9)*v;
end

function [state,trace]=localize(state,simulator,ch,cfg)
trace=struct('Channel',{},'Before',{},'After',{},'Bound',{},'Query',{});
while state.Status=="FOUND"
    r=state.MecRadius; c=state.MecCenter;
    if r<=cfg.ClearRadius
        q=c;
        if cfg.ProjectedClear
            q=certifiedClearPoint(simulator.Robot.Position,state.SafePolygon,c,r,cfg.ClearRadius);
        end
        if simulator.clear(q,ch,cfg), state.Status="CLEARED"; else, state.Status="UNRESOLVED"; end
        break
    end
    if r<=cfg.OpticalRadius && state.OpticalAttempts<cfg.OpticalAttempts ...
            && (state.OpticalAttempts==0||r<=.55*state.OpticalReferenceRadius)
        state.OpticalAttempts=state.OpticalAttempts+1; state.OpticalReferenceRadius=r;
        if simulator.clear(c,ch,cfg), state.Status="CLEARED"; break; end
        state.FailedOpticalAttemptCount=state.FailedOpticalAttemptCount+1;
    end
    slack=min((2*cfg.Beta*cosd(cfg.BearingError)-1)*r,999-r)-1e-6;
    if slack<0, state.Status="UNRESOLVED"; break; end
    d=norm(simulator.Robot.Position-c); q=c;
    if d>eps, q=c+min(1,slack/d)*(simulator.Robot.Position-c); end
    far=max(vecnorm(state.SafePolygon-q,2,2)); upper=(r+norm(q-c))/(2*cosd(cfg.BearingError));
    if far>=1000||upper>cfg.Beta*r+1e-4, error("Q3 contraction certificate failed"); end
    before=r; [state,type]=measure(state,simulator,q,ch,cfg);
    simulator.Robot.LocalizationCount=simulator.Robot.LocalizationCount+1;
    if type=="no_signal", error("Certified Q3 query unexpectedly missed"); end
    if state.Status=="FOUND"
        if state.MecRadius>upper+1e-3, error("Q3 measured contraction exceeded its bound"); end
        state.ContractionCount=state.ContractionCount+1;
        trace(end+1)=struct(Channel=ch,Before=before,After=state.MecRadius,Bound=upper,Query=q); %#ok<AGROW>
    end
    if state.ContractionCount>100, state.Status="UNRESOLVED"; end
end
end

function [state,type]=measure(state,simulator,p,ch,cfg)
reply=simulator.measure(p,ch,cfg); type=reply.Type;
if type=="no_signal"
    state.NoSignalPoints(end+1,:)=p;
elseif type=="near"
    state.Status="FOUND"; if simulator.clear(p,ch,cfg), state.Status="CLEARED"; end
else
    state.Status="FOUND"; state.PositivePoints(end+1,:)=p;
    state.Bearings(end+1)=reply.Bearing; state.ObservationCount=state.ObservationCount+1;
end
if state.Status=="FOUND"&&~isempty(state.PositivePoints), state=refresh(state,cfg); end
end

function state=refresh(state,cfg)
P=diskPolygon([0 0],cfg.TargetRadius,2.5);
for i=1:size(state.PositivePoints,1)
    p=state.PositivePoints(i,:); lo=deg2rad(state.Bearings(i)-cfg.BearingError); hi=deg2rad(state.Bearings(i)+cfg.BearingError);
    P=clip(P,[sin(lo),-cos(lo)],[sin(lo),-cos(lo)]*p.');
    P=clip(P,[-sin(hi),cos(hi)],[-sin(hi),cos(hi)]*p.');
    P=intersectDisk(P,p,cfg.ReceiveMax,5);
end
for s=state.NoSignalPoints.'
    for p=state.PositivePoints.'
        n=s.'-p.'; P=clip(P,n,(dot(s,s)-dot(p,p))/2+1e-6*max(1,norm(n)));
    end
end
if isempty(P), error("Q3 feasible region became empty"); end
state.SafePolygon=P; [state.MecCenter,state.MecRadius]=minimumEnclosingCircle2D(P);
state.MecHistory(end+1)=state.MecRadius;
end

function P=intersectDisk(P,c,r,step)
a=(0:step:360-step).'; n=[cosd(a),sind(a)];
for k=1:size(n,1), P=clip(P,n(k,:),dot(n(k,:),c)+r/cosd(step/2)); end
end
function P=diskPolygon(c,r,step)
a=(0:step:360-step).'; P=c+r/cosd(step/2)*[cosd(a),sind(a)];
end

function q=certifiedClearPoint(current,P,center,radius,limit)
% Nearest point that clears every location in the feasible polygon.
if radius>limit+1e-8, error("Q3 clear region exceeds radius"); end
safe=@(x) max(vecnorm(P-x,2,2))<=limit+1e-8;
if safe(current), q=current; return; end
points=center; r=limit-1e-6;
for i=1:size(P,1)
    v=P(i,:); d=norm(current-v);
    if d>1e-12
        x=v+r*(current-v)/d;
        if safe(x), points(end+1,:)=x; end %#ok<AGROW>
    end
end
for i=1:size(P,1)-1
    for j=i+1:size(P,1)
        a=P(i,:); b=P(j,:); d=norm(b-a);
        if d<=1e-10||d>2*r, continue; end
        mid=(a+b)/2; h=sqrt(max(0,r^2-d^2/4)); u=[-(b(2)-a(2)),b(1)-a(1)]/d;
        for sign=[-1,1]
            x=mid+sign*h*u;
            if safe(x), points(end+1,:)=x; end %#ok<AGROW>
        end
    end
end
[~,i]=min(vecnorm(points-current,2,2)); q=points(i,:);
if ~safe(q), error("Q3 projected clear point is unsafe"); end
end
function out=clip(P,n,b)
out=zeros(0,2); m=size(P,1); if m==0, return; end
for i=1:m
    p=P(i,:); q=P(mod(i,m)+1,:); ip=dot(n,p)<=b+1e-9; iq=dot(n,q)<=b+1e-9;
    if ip~=iq, out(end+1,:)=p+(b-dot(n,p))/dot(n,q-p)*(q-p); end %#ok<AGROW>
    if iq, out(end+1,:)=q; end %#ok<AGROW>
end
end

function [count,rate,passed]=truthMetrics(simulator,states,sourceCount,cleared)
if ~simulator.HasGroundTruth, count=nan; rate=nan; passed=nan; return; end
ok=true(20,1);
for ch=find(simulator.SourceExists).'
    P=states(ch).SafePolygon; g=simulator.SourcePosition(ch,:);
    ok(ch)=states(ch).Status=="CLEARED"||(~isempty(P)&&inpolygon(g(1),g(2),P(:,1),P(:,2)));
end
count=sourceCount; rate=cleared/sourceCount; passed=all(ok(simulator.SourceExists));
end
function d=pathLength(P), d=sum(vecnorm(diff(P),2,2)); end
function D=distanceMatrix(A,B)
D=sqrt((A(:,1)-B(:,1).').^2+(A(:,2)-B(:,2).').^2);
end

function writeResult(r,file)
T=table(r.Seed,r.SourceCount,r.ClearedCount,r.ClearRate,r.CoverageWorstDistance, ...
    r.SearchRouteLength,r.Robot.Distance,r.Robot.VirtualTime,r.Robot.MeasureCount, ...
    r.Robot.OpportunisticCount,r.Robot.LocalizationCount,r.Robot.ClearCount, ...
    r.Robot.FailedClearCount,r.SafeContainmentPassed,r.UnresolvedCount, ...
    r.CompletionCertified,r.MaxSourceCountReached,r.CompletionReason, ...
    r.RemainingCoverageCells,r.OpticalTrialCount,r.FailedOpticalAttemptCount, ...
    VariableNames=["seed","source_count","cleared_count","clear_rate", ...
    "worst_coverage_distance_m","base_route_length_m","total_distance_m", ...
    "virtual_time_s","measure_count","opportunistic_measure_count", ...
    "localization_measure_count","clear_count","failed_clear_count", ...
    "safe_containment_passed","unresolved_count","completion_certified", ...
    "max_source_count_reached","completion_reason","remaining_cells", ...
    "optical_trials","failed_optical_attempts"]); writetable(T,file);
end

function drawResult(r,file,cfg,cells)
f=figure(Visible="off",Color="w",Position=[50 50 1350 520]); theme(f,"light"); tiledlayout(1,2);
nexttile; t=linspace(0,2*pi,500); plot(cfg.TargetRadius*cos(t),cfg.TargetRadius*sin(t),'k-'); hold on
scatter(cells(:,1),cells(:,2),5,[.85 .85 .85],'filled'); plot(r.SearchPoints(:,1),r.SearchPoints(:,2),'o-','LineWidth',1.2);
axis equal; grid on; title(sprintf('Q3 certified coverage: %d stops',size(r.SearchPoints,1)));
nexttile; plot(cfg.TargetRadius*cos(t),cfg.TargetRadius*sin(t),'k-'); hold on; plot(r.Robot.Path(:,1),r.Robot.Path(:,2),'-');
if r.GroundTruthAvailable, plot(r.SourcePosition(r.SourceExists,1),r.SourcePosition(r.SourceExists,2),'r.','MarkerSize',16); end
axis equal; grid on; title(sprintf('cleared %d/%g, virtual %.1f min',r.ClearedCount,r.SourceCount,r.Robot.VirtualTime/60));
exportgraphics(f,file,Resolution=220,BackgroundColor='white'); close(f);
end
