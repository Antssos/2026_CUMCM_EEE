function [order,value]=vtimeRoute(start,points,mode,discount)
%VTIMEROUTE Open-route heuristic used by the selected Python policies.
if isempty(points), order=zeros(1,0); value=0; return; end
base=twoOpt(start,points,nearest(start,points));
if mode~="standard", base=relocate(start,points,base); end
paths={base};
if mode=="multistart"
    count=min(3,size(points,1)); addRelocate=true;
elseif mode=="wide"
    count=min(6,size(points,1)); addRelocate=true;
else
    count=0; addRelocate=false;
end
[~,starts]=sortrows([vecnorm(points-start,2,2),(1:size(points,1)).'],[1 2]);
for s=1:count
    k=starts(s);
    rest=setdiff(1:size(points,1),k,"stable");
    if isempty(rest), tail=zeros(1,0);
    else, tail=twoOpt(points(k,:),points(rest,:),nearest(points(k,:),points(rest,:))); end
    path=[k,rest(tail)];
    if addRelocate, path=relocate(start,points,path); end
    paths{end+1}=path; %#ok<AGROW>
end
scores=cellfun(@(p)routeScore(start,points,p,discount),paths);
[~,i]=min(scores); order=paths{i}; value=scores(i);
end

function order=nearest(start,points)
order=zeros(1,size(points,1)); left=1:size(points,1); p=start;
for i=1:numel(order)
    distances=sum((points(left,:)-p).^2,2);
    [~,j]=min(distances(:)); selected=left(j);
    if numel(selected)~=1
        error("vtimeRoute:nearest","Invalid nearest state: points=%dx%d left=%d p=%dx%d distances=%d", ...
            size(points,1),size(points,2),numel(left),size(p,1),size(p,2),numel(distances));
    end
    order(i)=selected; p=points(selected,:); left(j)=[];
end
end

function path=twoOpt(start,points,path)
for pass=1:12
    changed=false;
    for i=1:numel(path)-1
        before=start; if i>1, before=points(path(i-1),:); end
        for j=i+1:numel(path)
            old=norm(before-points(path(i),:)); new=norm(before-points(path(j),:));
            if j<numel(path)
                after=points(path(j+1),:);
                old=old+norm(points(path(j),:)-after);
                new=new+norm(points(path(i),:)-after);
            end
            if new+1e-7<old, path(i:j)=path(j:-1:i); changed=true; end
        end
    end
    if ~changed, break; end
end
end

function path=relocate(start,points,path)
for pass=1:3
    best=-1e-7; move=[];
    for i=1:numel(path)
        k=path(i); before=start; if i>1, before=points(path(i-1),:); end
        after=[]; if i<numel(path), after=points(path(i+1),:); end
        removed=norm(before-points(k,:));
        if ~isempty(after), removed=removed+norm(points(k,:)-after)-norm(before-after); end
        shorter=path; shorter(i)=[];
        for j=0:numel(shorter)
            a=start; if j>0, a=points(shorter(j),:); end
            b=[]; if j<numel(shorter), b=points(shorter(j+1),:); end
            added=norm(a-points(k,:));
            if ~isempty(b), added=added+norm(points(k,:)-b)-norm(a-b); end
            if added-removed<best, best=added-removed; move=[i,j]; end %#ok<AGROW>
        end
    end
    if isempty(move), break; end
    k=path(move(1)); path(move(1))=[]; path=[path(1:move(2)),k,path(move(2)+1:end)];
end
end

function value=routeScore(start,points,order,discount)
value=0; p=start; weight=1;
for k=order
    value=value+weight*norm(p-points(k,:)); p=points(k,:); weight=weight*discount;
end
end
