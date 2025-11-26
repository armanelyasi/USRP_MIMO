addpath('/home/arman/Documents/MIMO_OFDM/OFDMReceiverUsingSoftwareDefinedRadioExample')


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
ofdmRx                   = helperGetRadioParams(sysParam,radioDevice,sampleRate,centerFrequency,gain);

ofdmRx.SerialNum = "326F54A"; 
% Get the radio transmitter and spectrum analyzer system object system object for the user to visualize the transmitted waveform.
[radio,spectrumAnalyze] = helperGetRadioRxObj(ofdmRx);

% OFDM Demodulation
demodulatorOFDM = comm.OFDMDemodulator( ...
     'FFTLength',prm.FFTLength, ...
     'NumGuardBandCarriers',prm.NumGuardBandCarriers.', ...
     'RemoveDCCarrier',true, ...
     'PilotOutputPort',true, ...
     'PilotCarrierIndices',prm.PilotCarrierIndices.', ...
     'CyclicPrefixLength',prm.CyclicPrefixLength, ...
     'NumSymbols',numSTS, ... % preamble symbols alone
     'NumReceiveAntennas',numRx);

toverflow = 0; % Receiver overflow count

for frameNum = 1:dataParams.numFrames
    sysParam.frameNum = frameNum;

    % Receive one burst from the radio: 2 channels (MIMO)
    [rxWaveformAll, ~, overflow] = radio(); 

    toverflow = toverflow + overflow;

    rxOFDM = demodulatorOFDM( ...
        rxWaveformAll(1:end-(prm.numPadZeros),:));
    
    % Channel estimation from preamble
    %       numCarr, numSTS, numRx
    hD = helperMIMOChannelEstimate(rxOFDM(:,1:numSTS,:),prm); 
    
    % Calculate the feedback weights
    v = diagbfweights(hD);
end