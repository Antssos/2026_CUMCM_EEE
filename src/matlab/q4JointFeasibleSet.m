function varargout=q4JointFeasibleSet(action,varargin)
%Q4JOINTFEASIBLESET Conservative position/type/direction model for Q4.
switch action
    case "update", [varargout{1:nargout}]=update(varargin{:});
    case "shadow", varargout{1}=shadowEverywhere(varargin{:});
    case "visibleProbability", varargout{1}=predictedVisible(varargin{:});
    otherwise, error("Unknown Q4 joint-model action");
end
end

function [poly,branches,meta]=update(poly,pos,neg,binsDeg)
pos=unique(pos,"rows","stable"); neg=unique(neg,"rows","stable");
if isempty(neg)
    branches=emptyBranches; meta=struct(Forced=zeros(0,2),RhoLower=1000, ...
        OmniPossible=true,Active=false,BranchCount=0); return
end
[forced,lower]=forceShadow(poly,pos,neg); arcs=[0,2*pi];
for s=forced.'
    for p=pos.'
        v=p.'-s.'; arcs=intersectArcs(arcs,atan2(v(2),v(1)),pi/2+1e-10);
    end
end
ranges=cell(size(neg,1),1);
for i=1:size(neg,1), ranges{i}=rangePiece(poly,pos,neg(i,:)); end
omni=poly;
for i=1:size(neg,1)
    omni=intersection(omni,ranges{i}); omni=exteriorHull(omni,neg(i,:),1000);
    if isempty(omni), break; end
end
if ~isempty(forced), omni=zeros(0,2); end
branches=emptyBranches; vertices=omni;
pmax=maxDistance(poly,pos); nmax=maxDistance(poly,neg);
for arc=arcs.'
    count=max(1,ceil(diff(arc)/deg2rad(binsDeg)));
    for j=1:count
        lo=arc(1)+diff(arc)*(j-1)/count; hi=arc(1)+diff(arc)*j/count;
        mid=(lo+hi)/2; e=2*sin((hi-lo)/4); n=[cos(mid),sin(mid)]; part=poly;
        for i=1:size(pos,1)
            part=clip(part,n,dot(n,pos(i,:))+e*pmax(i)+2e-6);
        end
        for i=1:size(neg,1)
            if isempty(part), break; end
            rhs=-dot(n,neg(i,:))+e*nmax(i)+2e-6;
            if max(-part*n.')<=rhs, continue; end
            shadow=clip(part,-n,rhs); distant=intersection(part,ranges{i});
            distant=exteriorHull(distant,neg(i,:),1000);
            part=convexHull([shadow;distant]);
        end
        if ~isempty(part)
            branches(end+1)=struct(Lo=lo,Hi=hi,Polygon=part); %#ok<AGROW>
            vertices=[vertices;part]; %#ok<AGROW>
        end
    end
end
if isempty(vertices), error("Q4 joint range/direction union became empty"); end
poly=convexHull(vertices);
meta=struct(Forced=forced,RhoLower=lower,OmniPossible=~isempty(omni), ...
    Active=true,BranchCount=numel(branches));
end

function B=emptyBranches
B=struct('Lo',{},'Hi',{},'Polygon',{});
end

function [forced,lower]=forceShadow(poly,pos,neg)
lower=1000;
for p=pos.', lower=max(lower,pointPolygonDistance(p.',poly)-2e-6); end
forced=zeros(0,2);
for s=neg.'
    yes=max(vecnorm(poly-s.',2,2))<=lower-2e-6;
    for p=pos.'
        v=2*(p.'-s.'); d=dot(s,s)-dot(p,p);
        yes=yes||max(poly*v.'+d)<-1e-4;
    end
    if yes, forced(end+1,:)=s.'; end %#ok<AGROW>
end
end

function arcs=intersectArcs(arcs,angle,half)
left=mod(angle-half,2*pi); right=mod(angle+half,2*pi);
if left<=right, permit=[left right]; else, permit=[0 right;left 2*pi]; end
out=zeros(0,2);
for a=arcs.'
    for p=permit.'
        q=[max(a(1),p(1)),min(a(2),p(2))];
        if q(1)<=q(2)+1e-14, out(end+1,:)=q; end %#ok<AGROW>
    end
end
arcs=out;
end

function values=maxDistance(poly,points)
values=zeros(size(points,1),1);
for i=1:size(points,1), values(i)=max(vecnorm(poly-points(i,:),2,2)); end
end

function out=rangePiece(poly,pos,s)
out=poly;
for p=pos.'
    n=s-p.'; d=norm(n);
    if d<1e-10, out=zeros(0,2); return; end
    out=clip(out,n/d,(dot(s,s)-dot(p,p))/(2*d)+2e-6);
end
out=exteriorHull(out,s,1000);
end

function out=exteriorHull(poly,c,r)
if isempty(poly), out=poly; return; end
r=max(0,r-2e-5); f=sum((poly-c).^2,2)-r^2;
if all(f>=0), out=poly; return; end
if all(f<0), out=zeros(0,2); return; end
pts=poly(f>=0,:); m=size(poly,1);
for i=1:m
    a=poly(i,:)-c; b=poly(mod(i,m)+1,:)-c; v=b-a;
    A=dot(v,v); B=2*dot(a,v); C=dot(a,a)-r^2; disc=B^2-4*A*C;
    if A<eps||disc<0, continue; end
    for t=[(-B-sqrt(max(0,disc)))/(2*A),(-B+sqrt(max(0,disc)))/(2*A)]
        if t>=-1e-12&&t<=1+1e-12, pts(end+1,:)=c+a+min(1,max(0,t))*v; end %#ok<AGROW>
    end
end
out=convexHull(pts);
end

function out=intersection(poly,other)
out=poly; if isempty(poly)||isempty(other), out=zeros(0,2); return; end
if size(other,1)<3, return; end
other=convexHull(other); m=size(other,1);
for i=1:m
    a=other(i,:); b=other(mod(i,m)+1,:); v=b-a; n=[v(2),-v(1)]/norm(v);
    out=clip(out,n,dot(n,a)+2e-6); if isempty(out), return; end
end
end

function out=convexHull(points)
if size(points,1)<3, out=unique(points,"rows"); return; end
k=convhull(points(:,1),points(:,2),"Simplify",true); out=points(k(1:end-1),:);
end

function out=clip(poly,n,b)
out=zeros(0,2); m=size(poly,1); if m==0, return; end
for i=1:m
    p=poly(i,:); q=poly(mod(i,m)+1,:); ip=dot(n,p)<=b+1e-9; iq=dot(n,q)<=b+1e-9;
    if ip~=iq, out(end+1,:)=p+(b-dot(n,p))/dot(n,q-p)*(q-p); end %#ok<AGROW>
    if iq, out(end+1,:)=q; end %#ok<AGROW>
end
end

function yes=shadowEverywhere(q,branches)
yes=~isempty(branches);
for b=branches
    mid=(b.Lo+b.Hi)/2; e=2*sin((b.Hi-b.Lo)/4); n=[cos(mid),sin(mid)]; P=b.Polygon;
    if max((q-P)*n.'+e*vecnorm(q-P,2,2))>=-2e-6, yes=false; return; end
end
end

function probability=predictedVisible(q,branches)
if isempty(branches), probability=.5; return; end
weight=0; hit=0;
for b=branches
    P=b.Polygon; area=polyarea(P(:,1),P(:,2)); w=max(1e-12,area)*(b.Hi-b.Lo);
    g=mean(P,1); n=[cos((b.Lo+b.Hi)/2),sin((b.Lo+b.Hi)/2)];
    weight=weight+w; hit=hit+w*(dot(q-g,n)>=0);
end
probability=hit/max(weight,eps);
end

function d=pointPolygonDistance(p,P)
if inpolygon(p(1),p(2),P(:,1),P(:,2)), d=0; return; end
d=inf;
for i=1:size(P,1)
    a=P(i,:); v=P(mod(i,size(P,1))+1,:)-a; t=max(0,min(1,dot(p-a,v)/dot(v,v)));
    d=min(d,norm(p-a-t*v));
end
end
