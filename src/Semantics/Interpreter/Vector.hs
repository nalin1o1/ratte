{-# LANGUAGE LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances, 
             FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# LANGUAGE InstanceSigs #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Interpreter.Vector where

import Ast
import Semantics.Embedding.Vector

import Polysemy
import Polysemy.Fail
import Prelude hiding (print)
import Polysemy.Writer
import AstPrinting
import Data.Sum
import Semantics.Embedding.InterpEffects.Assignment

class Printable t where
    printVal :: t -> String

instance (Printable (Sum ts ()), Printable (t ())) => Printable (Sum (t ': ts) ()) where
    printVal :: Sum (t ': ts) () -> String
    printVal mv0 = case decompose mv0 of
        Right (i :: t ()) -> printVal i
        Left mv1 -> printVal mv1

instance Printable (Sum '[] ()) where
    printVal :: Sum '[] () -> String
    printVal _ = error "Empty sum type"

instance Printable a => Printable (Maybe a) where
    printVal :: Maybe a -> String
    printVal Nothing = "?"
    printVal (Just a) = printVal a

interpretVector :: forall t (r :: EffectRow) a.
    (ShowMLIR t, Printable t, Members '[Writer String, Assignment t, Fail] r)
    => Sem (Vector t ': r) a -> Sem r a
interpretVector = interpret $ \case
    Print [v] [] -> do
        [cv :: t] <- readVal [v]
        tell $ printVal cv ++ "\n"
        pure []
    Print [] ["stringLiteral" :^ StringAttr lit] -> tell lit >> pure []
    _ -> error "vector: unimplemented operation."