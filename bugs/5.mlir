// code below computes extended 1*1 i1. The output bits should be 01 (representing 1). 
// but the code computes 11. 
// The compilation issue comes from the function call, and inlining the function produces the correct result. 

// compile with 
// mlir-opt --canonicalize --convert-vector-to-llvm --convert-arith-to-llvm --convert-func-to-llvm
module {
  func.func @main() {
    %1 = arith.constant true
    %f1 = call @one() : () -> (i1)
    %low, %high = arith.mulsi_extended %f1, %1 : i1
    vector.print %f1 : i1
    vector.print %1 : i1
    vector.print str "expect %low=1, actual %low="
    vector.print %low : i1
    vector.print str "expect %high=0, actual %high="
    vector.print %high : i1
    return
  }
  func.func @one() -> (i1) {
    %18 = arith.constant 1 : i1 // 
    return %18 : i1
  }
}