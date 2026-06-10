{-# LANGUAGE BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances, FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# OPTIONS_GHC -Wall #-}

module Semantics.Utils where

import Polysemy
import Data.Functor
import Data.Maybe

fromMaybeOrError :: String -> Maybe a -> a
fromMaybeOrError _   (Just x) = x
fromMaybeOrError str Nothing = error str

getValueT :: String -> f b -> Sem (WithTactics e f m r) b
getValueT errorMessage fExprT = do
    ins <- getInspectorT
    return $ fromMaybeOrError errorMessage $ inspect ins fExprT

execTWithErr :: Functor f => String -> m b -> Sem (WithTactics e f m r) b
execTWithErr errorMsg region = runTSimple region >>= getValueT errorMsg

execTSimple :: Functor f => m b -> Sem (WithTactics e f m r) b
execTSimple = execTWithErr ""

-- similar to runTSimple but also passes in a custom effect eliminator
execT :: (Functor f) =>
    m a                                     -- region to be executed
    -> (Sem (e : r) (f a) -> Sem r (f b))   -- effect eliminator (applied to region)
    -> String                               -- error message on execution failure
    -> Sem (WithTactics e f m r) b
execT region recurse errorMsg = do
    regionT <- runT region <&> recurse
    raise regionT >>= getValueT errorMsg

stripF :: (Functor f)
    => (f a -> Sem r (f a)) -> Sem (WithTactics e f m r) (a -> Sem r a)
stripF ff = do
    ins <- getInspectorT
    f0 <- getInitialStateT
    let fn t = let ft = t <$ f0 in do
                    res <- ff ft
                    return $ fromJust (inspect ins res)
    return fn