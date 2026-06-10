// the function below does not lower with
// mlir-opt --test-lower-to-llvm out.mlir | mlir-cpu-runner --shared-libs ~/lib/mlir_c_runner --entry-point-result void -e main

// arith.addui_extended rejects when an input `index`-typed variable,
// that is returned from a function, is used as its argument

module {
  func.func @main() {
    %ca = arith.constant 5 : index
    %c1 = call @get_idx() : () -> (index)
    %sum, %overflow = arith.addui_extended %ca, %c1 : index, i1 
    vector.print %sum : index
    vector.print %overflow : i1
    return
  }
  func.func @get_idx() -> (index) {
    %c1 = arith.constant 1 : index
    return %c1 : index
  }
}