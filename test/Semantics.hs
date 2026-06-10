{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE DataKinds #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE PolyKinds #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE TypeFamilies #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# OPTIONS_GHC -Wall #-}

module Semantics where

import Test.Tasty
import Test.Tasty.HUnit

import GenLib
import Data.Map

scopingTests :: TestTree
scopingTests = testGroup "tests for Scoping" [
    let st = MkScopedTable Standard (fromList [("a", 1 :: Int)]) $ -- prop
                MkScopedTable IsolatedFromAbove (fromList [("b", 2)]) $
                    MkScopedTable Standard (fromList [("c", 3)]) Nil
    in testCase "in nested scoping: Standard -> IsolatedFromAbove -> Standard, visible variables should include all layers up until IsolatedFromAbove"
        $ tableAsMap (mlirVisible st) @?= fromList [("a", 1), ("b", 2)],

    let st = MkScopedTable Standard (fromList [("a", 1 :: Int)]) Nil
    in testCase "variable should be visible under standard scope"
        $ tableAsMap (mlirVisible st) @?= fromList [("a", 1)],

    let st = MkScopedTable Standard (fromList [(MkId 0, IntImpl 64 30)]) Nil
    in testCase "lookups on visible variable should be successful"
        $ lookups [MkId 0] (mlirVisible st) @?= Just [IntImpl 64 30]
    ]