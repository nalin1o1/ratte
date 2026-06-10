{-# LANGUAGE ScopedTypeVariables #-}

module Generation where

import Test.Tasty
import Test.Tasty.QuickCheck as QC
import Test.Tasty.HUnit

import qualified Data.Map as Map
import qualified Data.Set as Set

import GenLib hiding (arbitrary)

stateQueryProps :: TestTree
stateQueryProps = testGroup "environment queries" [
    QC.testProperty "i\\d+ is integer-like" $
        \(x :: Int) -> (x > 0) QC.==> intLike (MkT $ "i" ++ show x),

    testCase "index is integer-like" $
        assertBool "intLike Index == True" $ intLike Index,

    testCase "string is not integer-like" $
        assertBool "intLike $ MkT 'string' == False" $ not $ intLike (MkT "string"),

    testCase "tensors are not integer-like" $
        assertBool "intLike $ MkTensorType (C [I 3]) (MkT 'i32') == False" $ not $ intLike (MkTensorType (C [I 3]) (MkT "i32")),

    testCase "equality class of Type: equality" $
        assertBool "MkT 'i32' == MkT 'i32'" $ MkT "i32" == MkT "i32",
    
    testCase "equality class of Type: inequality of MkT types" $
        assertBool "MkT 'i32' /= MkT 'i64'" $ MkT "i32" /= MkT "i64",
    
    testCase "equality class of Type: inequality between MkT and TensorType" $
        assertBool "MkT 'i32' /= MkTensorType (C [I 3]) (MkT 'i32')" $ MkT "i32" /= MkTensorType (C [I 3]) (MkT "i32"),
    
    testCase "equality class of Type: inequality between MkT and FuncType" $
        assertBool "MkT 'i32' /= MkFuncType [MkT 'i32'] [MkT 'i32']" $ MkT "i32" /= MkFuncType [MkT "i32"] [MkT "i32"]
    ]

linAlgTests :: TestTree
linAlgTests = testGroup "linear algebra generation and utils tests" [
    QC.testProperty "permutationsOfLength m on list of length k generates k!/(k-m)! permutations" $
            QC.forAll (do
                l <- chooseInt (1, 8)
                v :: [Int] <- vectorOf l arbitrary
                m <- chooseInt (1, length v)
                return (v, m)) $
            \(ls, m) ->
                let k = length ls 
                in length (permutationsOfLength m ls) == product [(k-m+1)..k],
    testCase "permutationsOfLength 2 on list of length 2" $
        assertEqual "permutationsOfLength 2 [1, 2] == [[1, 2], [2, 1]]"
            [[1 :: Int, 2], [2, 1]]
            (permutationsOfLength 2 [1, 2]),
    testCase "differingIdx finds correctly the expanion indices" $
        assertEqual "differingIdx 0 [5, 3, 8, 2] [5, 8] == [1, 3]"
            [1, 3]
            (differingIdx 0 [5 :: Int, 3, 8, 2] [5, 8]),
    testCase "differingIdx finds correctly the expanion indices" $
        assertEqual "differingIdx 0 [5, 8] [5, 8] == []"
            []
            (differingIdx 0 [5 :: Int, 8] [5, 8]),
    testCase "isSublistOf identifies correctly sublists" $
        assertBool "isSublistOf [5, 8] [5, 3, 8] == True"
            (GenLib.isSublistOf [5 :: Int, 8] [5, 3, 8]),
    testCase "isSublistOf identifies correctly sublists" $
        assertBool "isSublistOf [5, 8] [5, 8] == True"
            (GenLib.isSublistOf [5 :: Int, 8] [5, 8]),
    testCase "isSublistOf identifies correctly sublists" $
        assertBool "isSublistOf [5, 8] [5] == False"
            (not $ GenLib.isSublistOf [5 :: Int, 8] [5])
    ]

funcFuncTests :: TestTree
funcFuncTests = testGroup "func.func generation tests" [
    testCase "functions which can be called in function environment" $
        assertEqual "with {i32, i64, str}, [fa, fc] are callable in {'fa': (i32, i64) -> (f32), 'fb': (f32) -> (i32), 'fc': (str) -> (bool)}"
            (Set.fromList $ callableFuncs
                (Set.fromList [I32, I64, MkT "str"])
                (Map.fromList [
                    ("fa", MkFuncType [I32, I64] [F32]),
                    ("fb", MkFuncType [F32] [I32]),
                    ("fc", MkFuncType [MkT "str"] [MkT "bool"])]))
            (Set.fromList ["fa", "fc"]),

    testCase "cycle checks for call graphs works on a triangle graph" $
        assertEqual "graph with edges (a->b, b->c) will have a loop if edge c->a is added."
            False
            (nonRecursive (Map.fromList [("a", Set.singleton "b"), ("b", Set.singleton "c")]) "c" "a"),

    testCase "cycle checks for new edge that involves node not in the graph yet" $
        assertEqual "graph with edges (a->b, b->c) will have no cycles if edge c->d is added."
            True
            (nonRecursive (Map.fromList [("a", Set.singleton "b"), ("b", Set.singleton "c")]) "c" "d"),

    testCase "cycle check for self loop 1" $
        assertEqual "graph with edges (a->b) will a cycle if (b->b) is added."
            False
            (nonRecursive (Map.fromList [("a", Set.singleton "b")]) "b" "b"),

    testCase "cycle check for self loop 2" $
        assertEqual "graph with edges (a->b, b->c) will a cycle if (b->b) is added."
            False
            (nonRecursive (Map.fromList [("a", Set.singleton "b"), ("b", Set.singleton "c")]) "b" "b"),

    testCase "cycle check for new edge that do not introduce a cycle" $
        assertEqual "graph with edges (a->b, b->c, c->d) will have no cycles if (b->d) is added."
            True
            (nonRecursive (Map.fromList [("a", Set.singleton "b"), ("b", Set.singleton "c"), ("c", Set.singleton "d")]) "b" "d"),

    testCase "cycle check: new edge that creates a cycle back to the source (size 2)" $
        assertEqual "graph with edges (a->b, b->c, a->c) will have cycle (a->b->a) if (b->a) is added."
            False
            (nonRecursive (Map.fromList [("a", Set.fromList ["b", "c"]), ("b", Set.singleton "c")]) "b" "a"),

    testCase "reachability check: reachability on a 3-node graph" $
        assertEqual "graph with edges (a->b, b->c, a->c, b->a), a is reachable from b."
            True
            (reachable (Map.fromList [("a", Set.fromList ["b", "c"]), ("b", Set.fromList ["c", "a"])]) Set.empty "b" "a"),

    testCase "cycle check: new edge that creates a cycle back to the source (size 3)" $
        assertEqual "graph with edges (a->c, c->d, b->d) will have cycle (a->c->d->a) if (d->a) is added."
            False
            (nonRecursive (Map.fromList [("a", Set.singleton "c"), ("c", Set.singleton "d"), ("b", Set.singleton "d")]) "d" "a"),

    testCase "reachability check: reachability on a 2-node graph" $
        assertEqual "graph with edges (a->b, b->a), a is reachable from b."
            True
            (reachable (Map.fromList [("a", Set.singleton "b"), ("b", Set.singleton "a")]) Set.empty "a" "b")
    ]