classdef problem2MecOnlyTest < matlab.unittest.TestCase
    methods (TestClassSetup)
        function addSourceFolder(testCase)
            root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(root,"src","matlab")));
        end
    end

    methods (Test)
        function mecSolverHandlesThreePointSupport(testCase)
            triangle = [0,0;1,0;0.5,sqrt(3)/2];

            [~,radius,support] = minimumEnclosingCircle2D(triangle);

            testCase.verifyEqual(radius,1/sqrt(3),AbsTol=1e-12);
            testCase.verifyEqual(numel(support),3);
        end

        function mecSolverHandlesCollinearDuplicatePoints(testCase)
            points = [0,0;4,0;2,0;4,0];

            [center,radius] = minimumEnclosingCircle2D(points);

            testCase.verifyEqual(center,[2,0],AbsTol=1e-12);
            testCase.verifyEqual(radius,2,AbsTol=1e-12);
        end

        function mecSolverHandlesObtuseTriangle(testCase)
            points = [0,0;4,0;1,1];

            [center,radius] = minimumEnclosingCircle2D(points);

            testCase.verifyEqual(center,[2,0],AbsTol=1e-12);
            testCase.verifyEqual(radius,2,AbsTol=1e-12);
        end

        function mecSolverIsPermutationInvariantForSquare(testCase)
            points = [-1,-1;1,-1;1,1;-1,1];

            [centerA,radiusA] = minimumEnclosingCircle2D(points);
            [centerB,radiusB] = minimumEnclosingCircle2D(points([3,1,4,2],:));

            testCase.verifyEqual(centerA,[0,0],AbsTol=1e-12);
            testCase.verifyEqual(centerB,centerA,AbsTol=1e-12);
            testCase.verifyEqual(radiusA,sqrt(2),AbsTol=1e-12);
            testCase.verifyEqual(radiusB,radiusA,AbsTol=1e-12);
        end

        function problem2ReturnsMecOnlyResult(testCase)
            result = problem2SecondPoint;
            fieldNames = lower(string(fieldnames(result)));

            testCase.verifySize(result.mecBounds,[1,2]);
            testCase.verifyLessThanOrEqual(result.mecBounds(1),result.mecBounds(2));
            testCase.verifyGreaterThan(result.mecBounds(1),0);
            testCase.verifyFalse(any(contains(fieldNames,"diameter")));
            testCase.verifyEqual(result.selectionCriterion, ...
                "仅最小化连续未来播报下最坏MEC半径的保守上界");
        end

        function problem2SelectsSmallestCandidateMecUpperBound(testCase)
            result = problem2SecondPoint;

            testCase.verifyEqual(result.mecBounds(2), ...
                min(result.candidateMecBounds(:,2)),AbsTol=1e-10);
            testCase.verifyGreaterThan(result.candidateCount,0);
            testCase.verifyGreaterThanOrEqual(result.competitiveCandidateCount,1);
            testCase.verifyEqual(result.spatialStepM,50);
            testCase.verifyEqual(result.angleStepDeg,0.10,AbsTol=1e-12);
        end

        function mecCandidateIsFeasibleAndBeatsBaseline(testCase)
            result = problem2SecondPoint;

            testCase.verifyLessThanOrEqual(result.maxConstraint,1e-7);
            testCase.verifyGreaterThan(result.optimalClearance, ...
                result.minimumSeparation+result.separationTolerance);
            testCase.verifyLessThan(result.mecBounds(2), ...
                result.referenceMecBounds(2));
            testCase.verifyLessThanOrEqual(result.mecBounds(2), ...
                result.historicalMecBounds(2)+1e-10);
        end

        function mecBoundsRejectPointInsideFirstPrior(testCase)
            testCase.verifyError(@() localizationMecBounds([10,0],1,5), ...
                "localizationMecBounds:SecondPointTooClose");
        end

        function mecBoundsRejectFiveMetreClearanceBoundary(testCase)
            testCase.verifyError(@() localizationMecBounds([0,0],1,5), ...
                "localizationMecBounds:SecondPointTooClose");
        end

        function mecBoundsAcceptSeparatedSecondPoint(testCase)
            bounds = localizationMecBounds([823.476,574.452],1,5);

            testCase.verifySize(bounds,[1,2]);
            testCase.verifyLessThanOrEqual(bounds(1),bounds(2));
            testCase.verifyGreaterThan(bounds(1),0);
        end

        function mecBoundsReturnCertificateDetails(testCase)
            [bounds,details] = localizationMecBounds([823.476,574.452],1,5,32);

            testCase.verifySize(bounds,[1,2]);
            testCase.verifyGreaterThan(details.lowerGridCount,1);
            testCase.verifyGreaterThan(details.upperGridCount,1);
            testCase.verifyEqual(details.priorArcSteps,32);
            testCase.verifyEqual(details.certificateWidth, ...
                bounds(2)-bounds(1),AbsTol=1e-12);
            testCase.verifyGreaterThanOrEqual( ...
                details.outerObservedBearingRangeDeg(2)- ...
                details.outerObservedBearingRangeDeg(1), ...
                details.innerObservedBearingRangeDeg(2)- ...
                details.innerObservedBearingRangeDeg(1));
        end

        function mecBoundsAreSymmetricAcrossFirstBearingAxis(testCase)
            points = [825,575;825,-575];

            bounds = localizationMecBounds(points,1,0.5,32);

            testCase.verifyEqual(bounds(1,:),bounds(2,:),AbsTol=1e-8);
        end

        function compatibilityEntryReturnsOnlyMecBounds(testCase)
            point = [823.476,574.452];

            direct = localizationMecBounds(point,1,5,32);
            compatibility = localizationGeometryBounds(point,1,5,32);

            testCase.verifySize(compatibility,[1,2]);
            testCase.verifyEqual(compatibility,direct,AbsTol=1e-12);
        end
    end
end
