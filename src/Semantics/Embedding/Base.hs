{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE InstanceSigs #-}

module Semantics.Embedding.Base where

import AstPrinting
import Ast
import Semantics.Embedding.InterpEffects

import Polysemy
import Data.Sum
import Prelude hiding ((<), (<=))
import Polysemy.State
import Polysemy.Writer
import Polysemy.Fail

type MLIRTypes ts = Sum ts ()

class ToSem e t where
    -- each statements potentially returns a list of values [v],
    -- which is used for block terminator statements to pass values between
    -- blocks/regions. in all other cases this is []
    toSem :: (Members '[BlockCall t, Assignment t, e] r) => (Operation -> Sem r [t]) -> (Operation -> Sem r [t]) -> Operation -> Sem r [t]

-- effects for the interpreter layer
type BaseEffects w t s = FunctionTable [t] ': FunctionEffects w t s
type BlockCallEffects w s = '[State s, Writer w, Fail]
type FunctionEffects w t s = '[Assignment t, Scope, BlockCall t, State s, Writer w, Fail]

type BlockEmbedding m t = (String, [t] -> m [t])
type RegionEmbedding m t = [t] -> m [t]

toSemBlock :: (Members '[Assignment t] r) => (Operation -> Sem r [t]) -> Block -> BlockEmbedding (Sem r) t
toSemBlock opSem blk = (blockName blk, \blkArgs -> do
    -- save block arguments to the environment
    mapM_ (uncurry (^:=)) (zip (map getVal (blockArgs blk)) blkArgs)
    let bodyOps = init $ ops blk
        terminatorOp = last $ ops blk
    mapM_ opSem bodyOps >> opSem terminatorOp -- run all body ops
    -- terminator op: should make a call to the next block (by name and argument) in the environment
    )

toSemRegion :: (Members '[BlockCall t, Assignment t] r) => (Operation -> Sem r [t]) -> Region -> RegionEmbedding (Sem r) t
toSemRegion opSem (MkRegion (entryBlk : blks)) = \blkArgs -> do
    -- add each block to the environment
    let blkEmbeddings = map (toSemBlock opSem) (entryBlk : blks)
        entryBlkName = blockName entryBlk
    mapM_ (uncurry newBlock) blkEmbeddings
    -- call the first block with the region arguments
    runBlock entryBlkName blkArgs <* clear
toSemRegion _ (MkRegion []) = const $ return []

unrecognizedOp :: Operation -> Sem r [t]
unrecognizedOp op = error ("cannot convert op to Sem: \n" ++ showMlir 2 op)

getIds :: [Value] -> [ValueId]
getIds = map valName

-- needs to have a merge operation at the end for the results
class PartialOrder a where
    comparable :: a -> a -> Bool
    (#<=) :: a -> a -> Bool

    -- default implementations
    (#>) :: a -> a -> Bool
    x #> y = not $ x #<= y

class PartialOrder a => Lattice a where
    join :: a -> a -> a
    meet :: a -> a -> a

instance PartialOrder (Sum '[] a) where
    comparable :: Sum '[] a -> Sum '[] a -> Bool
    comparable _ _ = False
    (#<=) :: Sum '[] a -> Sum '[] a -> Bool
    (#<=) _ _ = False

instance Lattice (Sum '[] a) where
    join :: Sum '[] a -> Sum '[] a -> Sum '[] a
    join a _ = a
    meet :: Sum '[] a -> Sum '[] a -> Sum '[] a
    meet a _ = a

instance (PartialOrder (t a), PartialOrder (Sum ts a)) => PartialOrder (Sum (t ': ts) a) where
    comparable :: Sum (t ': ts) a -> Sum (t ': ts) a -> Bool
    comparable mv0 mv1 = case (decompose mv0, decompose mv1) of
        (Right (i0 :: t a), Right (i1 :: t a)) -> comparable i0 i1
        (Left mv0', Left mv1') -> comparable mv0' mv1'
        _ -> False

    (#<=) :: Sum (t ': ts) a -> Sum (t ': ts) a -> Bool
    (#<=) mv0 mv1 = case (decompose mv0, decompose mv1) of
        (Right (i0 :: t a), Right (i1 :: t a)) -> i0 #<= i1
        (Left mv0', Left mv1') -> mv0' #<= mv1'
        _ -> error "(#<=): incompatible types"

instance (Lattice (t a), Lattice (Sum ts a)) => Lattice (Sum (t ': ts) a) where
    join :: Sum (t ': ts) a -> Sum (t ': ts) a -> Sum (t ': ts) a
    join mv0 mv1 = case (decompose mv0, decompose mv1) of
        (Right (i0 :: t a), Right (i1 :: t a)) -> inject $ join i0 i1
        (Left mv0', Left mv1') -> weaken $ join mv0' mv1'
        _ -> error "join: incompatible types"

    meet :: Sum (t ': ts) a -> Sum (t ': ts) a -> Sum (t ': ts) a
    meet mv0 mv1 = case (decompose mv0, decompose mv1) of
        (Right (i0 :: t a), Right (i1 :: t a)) -> inject $ meet i0 i1
        (Left mv0', Left mv1') -> weaken $ meet mv0' mv1'
        _ -> error "meet: incompatible types"