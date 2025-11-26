
addpath('/home/arman/Documents/MIMO_OFDM/OFDMReceiverUsingSoftwareDefinedRadioExample')
addpath('/home/arman/Documents/MIMO_OFDM/OFDMTransmitterUsingSoftwareDefinedRadioExample')


% The chosen set of OFDM parameters:
OFDMParams.FFTLength              = 256;   % FFT length
OFDMParams.CPLength               = 64;    % Cyclic prefix length
OFDMParams.NumSubcarriers         = 234;    % Number of sub-carriers in the band
OFDMParams.Subcarrierspacing      = 30e3;  % Sub-carrier spacing of 30 KHz
OFDMParams.PilotSubcarrierSpacing = 9;     % Pilot sub-carrier spacing
OFDMParams.channelBW              = 3e6;   % Bandwidth of the channel 3 MHz

% Data Parameters
dataParams.modOrder       = 4;   % Data modulation order
dataParams.coderate       = "1/2";   % Code rate
dataParams.numSymPerFrame = 30;   % Number of data symbols per frame 20 for setup1
dataParams.numFrames      = 144;   % Number of frames to transmit
dataParams.enableScopes   = true;                    % Switch to enable or disable the visibility of scopes
dataParams.verbosity      = false; 

radioDevice            = "B210";  % Choose the radio device for transmission
centerFrequency        = 3e9;  % Center Frequency
gain                   = 60;  % Set radio gain

[sysParam,txParam,trBlk] = helperOFDMSetParamsSDR(OFDMParams,dataParams);
sampleRate               = sysParam.scs*sysParam.FFTLen;                % Sample rate of signal
ofdmTx                   = helperGetRadioParams(sysParam,radioDevice,sampleRate,centerFrequency,gain);

ofdmTx.SerialNum = "326F4EB"; 
% Get the radio transmitter and spectrum analyzer system object system object for the user to visualize the transmitted waveform.
[radio,spectrumAnalyze] = helperGetRadioTxObj(ofdmTx);

%% Generate signal to be transmitted

s = rng(61);        % Set RNG state for repeatability

%% System Parameters
%
% Define parameters for the system. These parameters can be modified to
% explore their impact on the system.

% Single-user system with multiple streams
prm.numUsers = 1;            % Number of users
prm.numSTS = 2;             % Number of independent data streams, 4/8/16/32/64
prm.numTx = 2;              % Number of transmit antennas 
prm.numRx = 2;              % Number of receive antennas 
prm.bitsPerSubCarrier = log2(dataParams.modOrder);   % 2: QPSK, 4: 16QAM, 6: 64QAM, 8: 256QAM
prm.numDataSymbols = dataParams.numSymPerFrame;     % Number of OFDM data symbols

prm.fc = centerFrequency;                   % 4 GHz system
prm.chanSRate = 100e6;          % Channel sampling rate, 100 Msps

%% 
% Parameters to define the OFDM modulation employed for the system are
% specified below.

prm.FFTLength = OFDMParams.FFTLength; 
prm.CyclicPrefixLength = OFDMParams.CPLength; 
prm.numCarriers = OFDMParams.NumSubcarriers; 
prm.NumGuardBandCarriers = [7 6];
prm.PilotCarrierIndices = [26 54 90 118 140 168 204 232];
nonDataIdx = [(1:prm.NumGuardBandCarriers(1))'; prm.FFTLength/2+1; ...
              (prm.FFTLength-prm.NumGuardBandCarriers(2)+1:prm.FFTLength)'; ...
              prm.PilotCarrierIndices.';];
prm.CarriersLocations = setdiff((1:prm.FFTLength)',sort(nonDataIdx));

numTx = prm.numTx;
numRx = prm.numRx;
numSTS = prm.numSTS;
prm.numFrmBits = numSTS*prm.numDataSymbols*prm.numCarriers* ...
                 prm.bitsPerSubCarrier*1/3-6; % Account for termination bits

prm.modMode = dataParams.modOrder; % Modulation order
% Account for channel filter delay
prm.numPadZeros = 3*(prm.FFTLength+prm.CyclicPrefixLength); 

% Get transmit and receive array information
prm.numSTSVec = numSTS;
[isTxURA,expFactorTx,isRxURA,expFactorRx] = helperArrayInfo(prm,true);

%% Channel Sounding
%
% For a spatially multiplexed system, availability of channel information
% at the transmitter allows for precoding to be applied to maximize
% the signal energy in the direction and channel of interest. Under the
% assumption of a slowly varying channel, this is facilitated by sounding
% the channel first, wherein for a reference transmission, the receiver
% estimates the channel and feeds this information back to the transmitter.
%
% For the chosen system, a preamble signal is sent over all transmitting
% antenna elements, and processed at the receiver accounting for the
% channel. The receiver components perform pre-amplification, OFDM
% demodulation, frequency domain channel estimation, and calculation of the
% feedback weights based on channel diagonalization using singular value
% decomposition (SVD) per data subcarrier.

% Generate the preamble signal
preambleSigSTS = helperGenPreamble(prm);
%   repeat over numTx
preambleSig = zeros(size(preambleSigSTS,1),numTx);
for i = 1:numSTS
    preambleSig(:,(i-1)*expFactorTx+(1:expFactorTx)) = ...
        repmat(preambleSigSTS(:,i),1,expFactorTx);
end

tunderrun = 0; % Initialize count for underruns
for frameNum = 1:sysParam.numFrames+1
    underrun = radio(preambleSig);
    tunderrun = tunderrun + underrun;  % Total underruns
end
% Clean up the radio System object
release(radio);