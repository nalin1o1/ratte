{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE RankNTypes #-}
{-# OPTIONS_GHC -Wno-orphans #-}
{-# LANGUAGE TypeSynonymInstances #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE TypeApplications #-}

module Semantics.Capabilities.UsageAnalysis where

import Ast

import Semantics.ScopedTable
import Semantics.Capabilities.SemTable
import Control.Lens hiding (matching)
import AstPrinting
import Data.Maybe
import Semantics.Capabilities.TypeEnv
import MLIRGen
import Semantics.Embedding.Base

data Usage = ConstantVal | WellDefined | Undefined
    deriving (Show, Eq)
type UsageStatus = ScopedTable ValueId Usage

instance ShowMLIR Usage where
    showMlir :: Int -> Usage -> String
    showMlir _ ConstantVal = "constant"
    showMlir _ WellDefined = "well-defined"
    showMlir _ Undefined = "undefined"

class (HasSemTable ValueId Usage s) => HasUsageStatus s where
    usageStatusSem :: MOperation -> s -> s
    usageStatusSem = generalise evalUsageStatusSem

evalUsageStatusSem :: Operation -> UsageStatus -> UsageStatus
evalUsageStatusSem o =
    case _name o of
        "arith.constant" -> assignResultsAs o ConstantVal
        "tensor.from_elements" -> assignResultsAs o ConstantVal
        "tensor.empty" -> assignResultsAs o Undefined
        "tensor.fill" -> assignResultsAs o WellDefined
        _ -> propagate (getIds $ _operands o) (_results o) 
    where 
        n = length (o ^. results)
        propagate :: [ValueId] -> [Result] -> UsageStatus -> UsageStatus
        propagate vids ress status =
            let usages = fromMaybe 
                    (error $ showMlirTuple vids ++ " not all found in: " ++ showMlir 0 status) 
                    (lookups vids status)
            in if Undefined `notElem` usages
                then insertMany (map valName ress) (replicate (length ress) WellDefined) status
                else insertMany (map valName ress) (replicate (length ress) Undefined) status
        assignResultsAs :: Operation -> Usage -> UsageStatus -> UsageStatus
        assignResultsAs o' u = insertMany (map valName $ o' ^. results) (replicate n u)

chooseWellDefined :: forall s. (HasTypeEnv s, HasUsageStatus s) => (Type -> Bool) -> MLIRGen s ValueId
chooseWellDefined tp = do
    tenv <- getVisible @ValueId @Type @s
    fromJust <$> chooseKeyWhere @ValueId @Usage (
        \vid u ->
            (u /= Undefined)
            && tp (lookupE vid tenv))