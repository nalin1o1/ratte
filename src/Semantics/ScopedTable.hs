{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE TemplateHaskell #-}
{-# LANGUAGE RecordWildCards #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE NamedFieldPuns #-}
{-# LANGUAGE InstanceSigs #-}

module Semantics.ScopedTable where

import Semantics.Embedding.InterpEffects.Scope

import Control.Lens hiding (matching, elements, from, to)
import qualified Data.Map as Map
import AstPrinting
import Data.List hiding (lookup, insert)
import Utils
import Data.Maybe

data ScopedTable x y =
      MkScopedTable {
        _regionType :: RegionType,
        _curr :: Map.Map x y,
        _parent :: ScopedTable x y}
    | Nil
makeLenses ''ScopedTable

instance (ShowMLIR x, ShowMLIR y) => ShowMLIR (ScopedTable x y) where
    showMlir :: (ShowMLIR x, ShowMLIR y) => Int -> ScopedTable x y -> String
    showMlir n MkScopedTable {..} =
        "\n" ++ showTab n ++ "[" ++ show _regionType ++ "] " ++ "{\n"
        ++ intercalate "" [showTab n ++ showMlir' k ++ " -> " ++ showMlir' v ++ "\n" | (k, v) <- Map.toList _curr]
        ++ showTab n ++ "}\n"
        ++ showTab n ++ "v Parent v\n"
        ++ showMlir (n+1) _parent
    showMlir n Nil = showTab n ++ "{}\n"

-- foldScopedTable :: (Map.Map x y -> a) -> (a -> b -> b) -> b -> ScopedTable x y -> b
-- foldScopedTable q m e t = foldr (m . q) e (tableAsList t)

tableAsMaps :: ScopedTable x y -> [Map.Map x y]
tableAsMaps MkScopedTable {..} = _curr : tableAsMaps _parent
tableAsMaps Nil = []

tableAsMap :: (Ord x) => ScopedTable x y -> Map.Map x y
tableAsMap t = Map.unions (tableAsMaps t)

tableAsList :: (Ord x) => ScopedTable x y -> [(x, y)]
tableAsList = Map.toList . tableAsMap

insert :: Ord x => x -> y -> ScopedTable x y -> ScopedTable x y
-- insert x y MkScopedTable {..} = MkScopedTable {_regionType=_regionType, _curr=Map.insert x y _curr, _parent=_parent}
insert _ _ Nil = Nil
insert x y st = st & curr %~ Map.insert x y

reassign :: Ord x => x -> y -> ScopedTable x y -> ScopedTable x y
reassign _ _ Nil = Nil
reassign x y st = case lookupVisible x st of 
    Nothing -> insert x y st
    Just _ -> if Map.member x (st ^. curr) 
        then st & curr %~ Map.insert x y 
        else st & parent %~ reassign x y

insertWith :: Ord x => (y -> y -> y) -> x -> y -> ScopedTable x y -> ScopedTable x y
insertWith _ _ _ Nil = Nil
-- insertWith f x y MkScopedTable {..} = MkScopedTable {_regionType=_regionType, _curr=Map.insertWith f x y _curr, _parent=_parent}
insertWith f x y st = st & curr %~ Map.insertWith f x y

insertMany :: Ord x => [x] -> [y] -> ScopedTable x y -> ScopedTable x y
insertMany xs ys t = foldr (uncurry insert) t (zip xs ys)

(!) :: (Ord x) => ScopedTable x y -> x -> y
tab ! x = tableAsMap tab Map.! x

(!*) :: (Ord x) => ScopedTable x y -> [x] -> [y]
tab !* xs = map (tab !) xs 

lookup' :: (Ord x) => x -> ScopedTable x y -> Maybe y
lookup' x t = Map.lookup x (tableAsMap t)

lookupE :: (Ord x, ShowMLIR x, ShowMLIR y) => x -> ScopedTable x y -> y
lookupE x t = fromMaybe (error $ "lookupE: key " ++ showMlir 0 x ++ " not found in table:" ++ showMlir 0 t) (lookup' x t)

lookups :: (Ord x) => [x] -> ScopedTable x y -> Maybe [y]
lookups xs t = mapM (`lookup'` t) xs

(<!>) :: (Monad m, Ord x) => m (ScopedTable x y) -> m x -> m y
mtab <!> mx = (!) <$> mtab <*> mx

currentScope :: ScopedTable x y -> Map.Map x y
currentScope MkScopedTable {..} = _curr
currentScope Nil = error "currentScope: called on `Nil` ScopedTable"

hasKey :: (Ord x) => ScopedTable x y -> x -> Bool
tab `hasKey` x = x `Map.member` tableAsMap tab

emptyScopedTable :: ScopedTable x y
emptyScopedTable = MkScopedTable {_regionType=Standard, _curr=Map.empty, _parent=Nil}

tCloseScope :: ScopedTable x y -> ScopedTable x y
-- tCloseScope MkScopedTable {..} = _parent
tCloseScope MkScopedTable {_curr, _parent=Nil} = error "cannot close current scope: already at base scope"
tCloseScope MkScopedTable {_curr, _parent} = _parent
tCloseScope Nil = error "cannot close scope: current scope is Nil"

tNewScope :: RegionType -> ScopedTable x y -> ScopedTable x y
tNewScope sty t = MkScopedTable {_regionType=sty, _curr=Map.empty, _parent=t}

mlirVisible :: ScopedTable x y -> ScopedTable x y
mlirVisible Nil = Nil
mlirVisible st = case st ^. regionType of
    IsolatedFromAbove -> st & parent .~ Nil
    Standard -> st & parent %~ mlirVisible

lookupVisible :: (Ord x) => x -> ScopedTable x y -> Maybe y
lookupVisible x st = lookup' x (mlirVisible st)

filterFor :: ScopedTable x y -> (x -> y -> Bool) -> ScopedTable x y
filterFor MkScopedTable {..} p = MkScopedTable {
    _regionType=_regionType, 
    _curr=Map.filterWithKey p _curr, 
    _parent=filterFor _parent p}
filterFor Nil _ = Nil

keys :: (Ord x) => ScopedTable x y -> [x]
keys = Map.keys . tableAsMap

elements :: (Ord x) => ScopedTable x y -> [y]
elements = Map.elems . tableAsMap

keysWhere' :: (Ord x) => ScopedTable x y -> (x -> y -> Bool) -> [x]
keysWhere' tab = keys . filterFor tab

-- TODO: this can probably be done as a fold
valuesWhere' :: (Ord x) => ScopedTable x y -> (y -> Bool) -> [y]
valuesWhere' st cond = Map.elems $ matchingAsMap st cond
    where 
        matchingAsMap :: (Ord x) => ScopedTable x y -> (y -> Bool) -> Map.Map x y
        matchingAsMap MkScopedTable {..} cond' =
            let parentRes = _parent `matchingAsMap` cond' in
                parentRes `Map.union` Map.filter cond' _curr
        matchingAsMap Nil _ = Map.empty