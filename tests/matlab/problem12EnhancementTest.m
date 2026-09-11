classdef problem12EnhancementTest < matlab.unittest.TestCase
    methods (TestClassSetup)
        function addSourceFolder(testCase)
            root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(root,"src","matlab")));
        end
    end

    methods (Test)
        function problem1ReturnsDiameterCircleCoverage(testCase)
            points = [-600,0; 900,-400; 0,1000];
            target = [300,400];
            bearings = atan2d(target(2)-points(:,2),target(1)-points(:,1));

            result = problem1Localization(points,bearings,1);

            testCase.verifyEqual(result.status,"bounded");
            testCase.verifyEqual(result.circleRadius,result.diameter/2,AbsTol=1e-12);
            testCase.verifyTrue(result.diameterCircleCovers);
            testCase.verifyGreaterThanOrEqual(result.maximumCircleExcess,0);
            testCase.verifyFalse(isfield(result,"mecRadius"));
        end

        function problem2MecSolverHandlesThreePointSupport(testCase)
            triangle = [0,0; 1,0; 0.5,sqrt(3)/2];

            [~,radius,support] = minimumEnclosingCircle2D(triangle);

            testCase.verifyEqual(radius,1/sqrt(3),AbsTol=1e-12);
            testCase.verifyEqual(numel(support),3);
        end

        function problem2ReturnsOrderedMecBounds(testCase)
            result = problem2SecondPoint;

            testCase.verifyLessThanOrEqual( ...
                result.geometricDiameterBounds(1),result.geometricDiameterBounds(2));
            testCase.verifyGreaterThan(result.geometricDiameterBounds(1),0);
            testCase.verifyLessThanOrEqual( ...
                result.geometricMecBounds(1),result.geometricMecBounds(2));
            testCase.verifyGreaterThan(result.geometricMecBounds(1),0);
            testCase.verifyEqual(result.mecShortlistSize,10);
            testCase.verifyGreaterThan(result.candidateCount,result.mecShortlistSize);
            testCase.verifyEqual(result.geometricMecBounds(2), ...
                min(result.fineGeometryBounds(:,4)),AbsTol=1e-10);
            testCase.verifyGreaterThanOrEqual(result.geometricMecBounds(1), ...
                result.geometricDiameterBounds(1)/2-1e-9);
            testCase.verifyLessThanOrEqual(result.geometricMecBounds(2), ...
                result.geometricDiameterBounds(2)/sqrt(3)+1e-9);
            testCase.verifyTrue(result.angleOptimization.accepted);
            testCase.verifyTrue(result.errorOptimization.accepted);
            testCase.verifyTrue(ismember(result.angleExitflag,[1,4,5]));
            testCase.verifyTrue(ismember(result.errorExitflag,[1,4,5]));
        end

        function mecCandidateIsFeasibleAndBeatsBaseline(testCase)
            result = problem2SecondPoint;

            testCase.verifyLessThanOrEqual(result.geometricMetrics.maxConstraint,1e-7);
            testCase.verifyLessThan(result.geometricMecBounds(2), ...
                result.referenceMecBounds(3,2));
        end

        function mecBoundsRejectsPointInsideFirstPrior(testCase)
            testCase.verifyError(@() localizationMecBounds([10,0],1,5), ...
                "localizationMecBounds:SecondPointTooClose");
        end

        function mecBoundsRejectsPointAtFiveMetreClearanceBoundary(testCase)
            testCase.verifyError(@() localizationMecBounds([0,0],1,5), ...
                "localizationMecBounds:SecondPointTooClose");
        end

        function mecBoundsAcceptsSeparatedSecondPoint(testCase)
            bounds = localizationMecBounds([823.476,574.452],1,5);

            testCase.verifySize(bounds,[1,2]);
            testCase.verifyLessThanOrEqual(bounds(1),bounds(2));
            testCase.verifyGreaterThan(bounds(1),0);
        end

        function geometryBoundsReturnDiameterAndMecCertificates(testCase)
            point = [823.476,574.452];
            [bounds,details] = localizationGeometryBounds(point,1,5);
            legacyMecBounds = localizationMecBounds(point,1,5);

            testCase.verifySize(bounds,[1,4]);
            testCase.verifyLessThanOrEqual(bounds(1),bounds(2));
            testCase.verifyLessThanOrEqual(bounds(3),bounds(4));
            testCase.verifyGreaterThan(bounds(1),0);
            testCase.verifyGreaterThan(bounds(3),0);
            testCase.verifyEqual(legacyMecBounds,bounds(3:4),AbsTol=1e-12);
            testCase.verifyGreaterThan(details.lowerGridCount,1);
            testCase.verifyGreaterThanOrEqual( ...
                details.outerObservedBearingRangeDeg(2)- ...
                details.outerObservedBearingRangeDeg(1), ...
                details.innerObservedBearingRangeDeg(2)- ...
                details.innerObservedBearingRangeDeg(1));
        end
    end
end
