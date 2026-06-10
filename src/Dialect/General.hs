{-# OPTIONS_GHC -Wall #-}

module Dialect.General where

import Ast hiding (blockArgs, blockName)
import MLIRGen
import Data.Maybe
import Semantics.Capabilities.TypeEnv
import Semantics.Capabilities.VarId
import Semantics.Capabilities.Scoping
import Semantics.Embedding.InterpEffects.Scope

import Control.Monad.Trans.Class
import qualified Control.Monad.Trans.Writer as W
import Distribution
import Semantics.Capabilities.SemTable
import Debug.Trace
import AstPrinting
import Dialect.Builtin

endGenOp :: MOperation
endGenOp = Single $ MkOp {_results=[], _name="gen.end", _operands=[], _successors=[], _regions=[], _attrs=[], _opT=[]-->[]}

-- default no-op is a constant operation that does not bind to any results
noOp :: MOperation
noOp = Single $ MkOp {
    _results=[], _name="arith.constant", _operands=[], _successors=[], _regions=[], _attrs=["value" :^ IntegerAttr I64 0], _opT=[]-->[I64]}

-- type MLIRGen' s a = WriterT MOperation (MLIRGen s) a

newtype MLIRGen' s a = MLIRGen' { getMLIRGen' :: W.WriterT MOperation (MLIRGen s) a }

instance Functor (MLIRGen' s) where
    fmap f ma = MLIRGen' $ fmap f (getMLIRGen' ma)
instance Applicative (MLIRGen' s) where
    pure = MLIRGen' . pure
    f <*> a = MLIRGen' $ getMLIRGen' f <*> getMLIRGen' a
instance Monad (MLIRGen' s) where
    ma >>= f = MLIRGen' $ getMLIRGen' ma >>= (getMLIRGen' . f)
instance MonadFail  (MLIRGen' s) where
    fail = liftMLIRGen . fail

runOps :: MLIRGen' s a -> MLIRGen s a
runOps ma = fst <$> W.runWriterT (getMLIRGen' ma)

getOps :: MLIRGen' s a -> MLIRGen s MOperation
getOps = W.execWriterT . getMLIRGen'

tell :: MOperation -> MLIRGen' s ()
tell = MLIRGen' . W.tell

liftMLIRGen :: MLIRGen s a -> MLIRGen' s a
liftMLIRGen = MLIRGen' . lift

-- can maybe factor the second arg out into a Writer monad, to concatenate Operations together
operation' :: (
    HasVarId s,
    HasTypeEnv s
    ) => String -> [Value] -> [Attribute] -> OperationT -> [MLIRGen s Region] -> MLIRGen' s [Value]
operation' opName oprnds atrbs opTy rgnsGen = do
    -- TODO: can generate required constants for the operation here, if required.
    resValues <- liftMLIRGen $ values (to opTy)
    rgns <- liftMLIRGen $ sequence rgnsGen
    let generated = MkOp {_results=resValues, _name=opName, _operands=oprnds, _successors=[], _regions=rgns, _attrs=atrbs, _opT=opTy}
    tell $ Single generated
    debugMode <- liftMLIRGen $ view debug
    if debugMode then trace (showMlir 0 generated) $ return resValues
    else return resValues

operation :: (
    HasVarId s,
    HasTypeEnv s
    ) => String -> [Value] -> [Attribute] -> OperationT -> [MLIRGen s Region] -> MLIRGen s Operation
operation opName oprnds atrbs opTy rgnsGen = head . retrieve <$> getOps (operation' opName oprnds atrbs opTy rgnsGen)

block :: String -> [Value] -> MLIRGen s [MOperation] -> MLIRGen s Block
block blockName blockArgs bodyGen = MkBlock blockName (map MkTv blockArgs) . collapse <$> bodyGen

block' :: String -> [Value] -> MLIRGen' s a -> MLIRGen s Block
block' blockName blockArgs bodyGen = MkBlock blockName (map MkTv blockArgs) . retrieve <$> getOps bodyGen

blockT :: (HasVarId s, HasTypeEnv s) =>
    String -> [Type] -> MLIRGen s [MOperation] -> MLIRGen s Block
blockT blockName blockArgTys bodyGen = do
    blockArgs <- values blockArgTys
    MkBlock blockName (map MkTv blockArgs) . collapse <$> bodyGen

regionTrait :: (Scoping s) => RegionType -> MLIRGen s a -> MLIRGen s a
regionTrait rt ma = newScope rt *> ma <* closeScope

region :: (Scoping s) => RegionType -> [MLIRGen s Block] -> MLIRGen s Region
region rTy blocksGen = regionTrait rTy $ MkRegion <$> sequence blocksGen

-- return indices that are equal to Nil
checkNils :: [Maybe a] -> [Int]
checkNils mas = [i | (i, ma) <- zip [0..] mas, isNothing ma]

-- precondition: for opTy = (t1, ..., tn) -> (o1, ..., om): 
-- values of type t1, ..., tn are available
-- generate output values (results) o1, ..., o2
-- returns an operation connecting these values together
genBasicOp :: (HasVarId s, HasTypeEnv s) => OperationT -> String -> MLIRGen s Operation
genBasicOp opTy opName = do
    maybeOprnds <- mapM chooseKeyWithValue (from opTy)
    let unsatisfiedIdxs = checkNils maybeOprnds
        unsatisfiedTys = map (from opTy !!) unsatisfiedIdxs
        oprndIds = if not $ null unsatisfiedIdxs
            then error $
                opName ++ ": operands " ++
                show (zip unsatisfiedTys unsatisfiedIdxs) ++
                " do not exist yet in environment."
            else map fromJust maybeOprnds
        oprnds = zipWith MkVal (from opTy) oprndIds
    operation opName oprnds [] opTy []

genPassthroughOp :: (HasVarId s, HasTypeEnv s) => OperationT -> String -> MLIRGen s MOperation
genPassthroughOp opTy opName = Single <$> genBasicOp opTy opName

genTerminator :: (HasVarId s, HasTypeEnv s) => [Type] -> String -> MLIRGen s MOperation
genTerminator reqTy = genPassthroughOp (MkOpT reqTy [])

genGeom :: [MLIRGen s MOperation] -> Int -> MLIRGen s [MOperation]
genGeom = geometric endGenOp