classdef problem12EnhancementTest < matlab.unittest.TestCase
    methods (TestClassSetup)
        function addSourceFolder(testCase)
            root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(root,"src","matlab")));
        end
    end

    methods (Test)
        function problem1ReturnsMecCertificate(testCase)
            points = [-600,0; 900,-400; 0,1000];
            target = [300,400];
            bearings = atan2d(target(2)-points(:,2),target(1)-points(:,1));

            result = problem1Localization(points,bearings,1);

            testCase.verifyEqual(result.status,"bounded");
            testCase.verifyLessThanOrEqual(result.mecRadius,result.diameter/sqrt(3)+1e-9);
            testCase.verifyGreaterThanOrEqual(result.mecRadius,result.diameter/2-1e-9);
        end

        function sharedMecHandlesThreePointSupport(testCase)
            triangle = [0,0; 1,0; 0.5,sqrt(3)/2];

            [~,radius,support] = minimumEnclosingCircle2D(triangle);

            testCase.verifyEqual(radius,1/sqrt(3),AbsTol=1e-12);
            testCase.verifyEqual(numel(support),3);
        end

        function problem2ReturnsOrderedMecBounds(testCase)
            result = problem2SecondPoint;

            testCase.verifyLessThanOrEqual( ...
                result.geometricMecBounds(1),result.geometricMecBounds(2));
            testCase.verifyGreaterThan(result.geometricMecBounds(1),0);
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
    end
end
