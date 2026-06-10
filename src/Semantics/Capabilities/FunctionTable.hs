{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Capabilities.FunctionTable where

import Ast
import Semantics.ScopedTable

import qualified Data.Set as Set

-- funcEnv is actually a subtype of SymbolEnv, Symbol->Operation
-- but this is for now not needed, as we only want function calls out of the symbol table
type FuncEnv = ScopedTable Symbol Type
type FuncCallGraph = ScopedTable Symbol (Set.Set Symbol)

class HasFunctionTable t x s where
    sAddFunc :: Symbol -> (t -> x) -> s -> s
    sCallFunc :: s -> Symbol -> t -> x