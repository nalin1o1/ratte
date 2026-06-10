FROM python:3.11-slim

# Install Haskell dependencies (if necessary)
# Install dependencies for ghcup
RUN apt-get update && apt-get install -y \
    curl \
    build-essential \
    libncurses-dev \
    libgmp-dev \
    libffi-dev \
    libssl-dev \
    zlib1g-dev \
    libtinfo-dev

# Install ghcup (GHC version manager)
RUN curl -sSL https://get-ghcup.haskell.org | sh

# Add ghcup to path
ENV PATH="/root/.ghcup/bin:${PATH}"

# Install GHC 9.4.5
RUN ghcup install ghc 9.4.5
RUN ghcup set ghc 9.4.5

# Install cabal
RUN ghcup install cabal

# Update cabal
RUN cabal update

WORKDIR /app

COPY . .

RUN cabal build exe:mlir-quickcheck
RUN cabal build exe:ref-interpreter
RUN cabal test

CMD ["bash"]