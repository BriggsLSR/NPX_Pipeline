%% Concatenate files for sorting w/ kilosort
channelMapFile = 'neuropixPhase3B1_kilosortChanMap.mat';
numFilesOptions = {'1','2','3','4','5','7','8','11','12','13', '22','24','25','27'};
[nameIdx, nameOk] = listdlg('PromptString', 'How many files to load?', ...
    'SelectionMode', 'single', ...
    'ListString', numFilesOptions);
if nameOk
    numRep = str2double(numFilesOptions{nameIdx});
else
    error('Number of files selection cancelled');
end

for r = 1:numRep
    path = uigetdir('Z:\Data\Acute\Ferrets\DataFolders\Raw NPX Data\*.ap.bin');
    Datafiles(r) = Neuropixel.ImecDataset(path, 'channelMap', channelMapFile);
    imecList{r} = Datafiles(r);
    [filetypeOption, ~] = listdlg('PromptString', 'Select filetype:', ...
        'ListString', {'tun','mseq','flash','bars','LEDTest','movies','other'}, ...
        'SelectionMode', 'single');
    filetype(r) = filetypeOption;
    [fileIDOption, ~] = listdlg('PromptString', 'Select fileID type:', ...
        'ListString', {'ori=1','con=2','sf=3','tf=4','size=5','mseq','fB','fW','0°','90°','180°','270°', '1Hz', '10Hz', '20Hz', 'Pt1', 'Pt2', 'Pt3', 'other'}, ...
        'SelectionMode', 'single');
    fileID(r) = fileIDOption;
    [LEDtypeOption, ~] = listdlg('PromptString', 'Select LED type:', ...
        'ListString', {'0','1'}, ...
        'SelectionMode', 'single');
    LEDtype(r) = LEDtypeOption;
end

% Get timestamps from IMEC sync channel and NIDQ for comparison
% Preallocate arrays
syncTS = cell(numRep, 1);
TS = cell(numRep, 1);
StimTS = struct('gratcyclets', cell(numRep, 1));
% Get Timestamps from IMEC sync channel
for k = 1:numRep                                                            % Loop through each file in listToConcat
    currentFile = Datafiles(k);                                             % Get the current file from the list
    sync = currentFile.readSync();                                          % Read sync data from the current file
    syncTimestamp =[];                                                      % Initialize an empty array to store timestamps
    j=0;                                                                    % Initialize the counter for timestamps
    for i=2:length(sync)                                                    % Loop through the sync data starting from the second element
        if sync(i) ~= 0 && sync(i-1) == 0                                   % Check if there's a transition from 0 to non-zero
            j=j+1;                                                          % Increment the counter
            syncTimestamp(j)=i;
            syncTimestamp = syncTimestamp / 30000;                          % Convert to seconds
            StimTS(k).gratcyclets = syncTimestamp;                          % Store timestamps in StimTS
            syncTS{k} = syncTimestamp;
        end
    end
end

% Get Timestamps from NIDQ data 'D' (Digital) or 'A' (Analog)
[dataTypeOption, ~] = listdlg('PromptString', 'data Type D=1 or A=0)', ...
    'ListString', {'1', '0'}, ...
    'SelectionMode', 'single');  % Prompt for NIDQ dataType
dataType = dataTypeOption;
switch dataType
    case 1
        for k = 1:numRep
            currentFile = Datafiles(k);                                     % Get the current file from the list
            [meta, dataArray, srate, digArray] = GetNIDQdata(dataType);     % GUI pops up to select NIDQ.bin files for current file
            syncTimestamp = [];                                             % Initialize empty arrays to store syncTimestamp
            timestamp = [];                                                 % Initialize arrays to store event timestamps
            j = 0;
            v = 0;
            for i = 2:length(digArray(1,:))                                 % Loop through the digital array to find transitions
                if digArray(1,i) == 1 && digArray(1,i-1) == 0               % Sync timestamp: Check for transition from 0 to 1 in channel 1
                    j = j + 1;
                    syncTimestamp(j) = i;
                end
                if digArray(2,i) == 1 && digArray(2,i-1) == 0               % Event timestamp: Check for transition from 0 to 1 in channel 2
                    v = v + 1;
                    timestamp(v) = i;
                end
            end
            syncTimestamp = syncTimestamp / srate;                          % Convert the syncTimestamps to seconds
            syncTS{k} = syncTimestamp;
            StimTS(k).gratcyclets = syncTimestamp;
            timestamp = timestamp / srate;                                  % Convert the event timestamps to seconds
            TS{k} = timestamp;
        end
    case 0                                                                  % For if data is in Analog channel
        for k = 1:numRep
            currentFile = DataFiles(k);                                     % Get the current file from the list
            [meta, dataArray, srate] = GetNIDQdata(dataType);               % GUI pops up to select NIDQ.bin files for current file
            syncTimestamp = [];                                             % Initialize empty arrays to store syncTimestamp
            timestamp = [];                                                 % Initialize arrays to store event timestamps
            j = 0;
            v = 0;
            for i = 2:length(dataArray(2,:))                                % Sync channel
                if dataArray(2,i) > 2 && dataArray(2,i-1) < 1
                    j = j + 1;
                    syncTimestamp(j) = i;
                end
            end
            for i = 2:length(dataArray(3,:))                                % Event channel
                if dataArray(3,i) - dataArray(3,i-1) > 100
                    v = v + 1;
                    timestamp(v) = i;
                end
            end
            syncTimestamp = syncTimestamp / srate;                          % Convert the syncTimestamps to seconds
            syncTS{k} = syncTimestamp;
            StimTS(k).gratcyclets = syncTimestamp;                          % Store timestamps in StimTS struct
            timestamp = timestamp / srate;                                  % Convert the event timestamps to seconds
            TS{k} = timestamp;
        end
end

% Save files for kilosort
path2 = uigetdir('Z:\Data\Acute\Ferrets\DataFolders\NPX work');
OutputData = Neuropixel.ImecDataset.writeConcatenatedFileMatchGains(imecList, path2);
[datafileX, ~] = uiputfile('*.mat', 'Save As', fullfile(path2, 'nameyourfile.mat'));
save(fullfile(path2, datafileX), 'OutputData', 'TS', 'syncTS', 'StimTS', 'channelMapFile', 'imecList', 'filetype', 'fileID', 'LEDtype', '-mat');
% clear .......... before moving to next

%% Run kilosort 2
kilosort

% clear .......... before moving to next

%%
% Run Phy

%% Load kilosort dataset and other plotting
path3 = uigetdir('Z:\Data\Acute\Ferrets\DataFolders\NPX work\Sorted NPX');
channelMapFile = 'neuropixPhase3B2_kilosortChanMap.mat';%neuropixPhase3B1_kilosortChanMap.mat(remember to use this one for white data)
addpath(path3);
[datafile] = uigetfile(path3);
PreDataStruct = load(datafile);
dataset=PreDataStruct.OutputData;
ks=Neuropixel.KilosortDataset(path3,'channelMap', channelMapFile);
ks.load()
metrics = ks.computeMetrics();
GoodUnits2 = find(ks.cluster_groups=={'good'});
metrics.plotClusterWaveformAtCentroid('cluster_ids', ks.clusters_good, 'plotRecordingSites', true)

%% Segment your kilosort output dataset
tsi = Neuropixel.TrialSegmentationInfo(length(dataset.sourceDatasets), dataset.fsAP);
tsi.idxStart= dataset.concatenationInfoAP.startIdx;
tsi.idxStop= dataset.concatenationInfoAP.stopIdx;
tsi.trialId= 1:length(tsi.idxStart);
trialIds=tsi.trialId;
seg=Neuropixel.KilosortTrialSegmentedDataset(ks, tsi, trialIds);

%% Initialize variables and output data structures to be populated with segmented kilosort data
filetype = PreDataStruct.filetype;
fileID = PreDataStruct.fileID;
LEDtype = PreDataStruct.LEDtype;
TS = PreDataStruct.TS;
stimTS = PreDataStruct.StimTS;
npxTuningData=[]; t=1;
npxMseqData=[]; m=1;
npxFlashData=[]; f=1;
npxBarsData=[]; b=1;
npxLEDData=[]; l=1;
for i=1:length(seg.spike_times_ms_rel_start(:,1))
    switch filetype(i)
        case 1
            npxTuningData(t).file=dataset.sourceDatasets(i,1).fileStem;
            npxTuningData(t).spiketimes=seg.spike_times_ms_rel_start(i,:);
            npxTuningData(t).gratcyclets = stimTS(i).gratcyclets;
            npxTuningData(t).Synctimestamps=TS(i);
            npxTuningData(t).timeshift=0;
            npxTuningData(t).fileID=fileID(i);
            npxTuningData(t).LEDtype=LEDtype(i);
            [visagedatafile] = uigetfile('Z:\Data\Acute\Ferrets\DataFolders\VisageMatlabData\'); 
            npxTuningData(t).results = load(visagedatafile);
            t=t+1;
        case 2
            npxMseqData(m).file=dataset.sourceDatasets(i,1).fileStem;
            npxMseqData(m).spiketimes=seg.spike_times_ms_rel_start(i,:);
            npxMseqData(m).gratcyclets = stimTS(i).gratcyclets;
            npxMseqData(m).Synctimestamps=TS(i);
            npxMseqData(m).timeshift=0;
            npxMseqData(m).fileID=fileID(i);
            npxMseqData(m).LEDtype=LEDtype(i);
            npxMseqData(m).trialendts = [];
            [visagedatafile] = uigetfile('Z:\Data\Acute\Ferrets\DataFolders\VisageMatlabData\');
            npxMseqData(m).results = load(visagedatafile);
            m=m+1;
        case 3
            npxFlashData(f).file=dataset.sourceDatasets(i,1).fileStem;
            npxFlashData(f).spiketimes=seg.spike_times_ms_rel_start(i,:);
            npxFlashData(f).gratcyclets = stimTS(i).gratcyclets;
            npxFlashData(f).Synctimestamps=TS(i);
            npxFlashData(f).timeshift=0;
            npxFlashData(f).fileID=fileID(i);
            npxFlashData(f).LEDtype=LEDtype(i);
            [visagedatafile] = uigetfile('Z:\Data\Acute\Ferrets\DataFolders\VisageMatlabData\');
            npxFlashData(f).results = load(visagedatafile);
            f=f+1;
        case 4
            npxBarsData(b).file=dataset.sourceDatasets(i,1).fileStem;
            npxBarsData(b).spiketimes=seg.spike_times_ms_rel_start(i,:);
            npxBarsData(b).gratcyclets = stimTS(i).gratcyclets;
            npxBarsData(b).Synctimestamps=TS(i);
            npxBarsData(b).timeshift=0;
            npxBarsData(b).fileID=fileID(i);
            npxBarsData(b).LEDtype=LEDtype(i);
            [visagedatafile] = uigetfile('Z:\Data\Acute\Ferrets\DataFolders\VisageMatlabData\');
            npxBarsData(b).results = load(visagedatafile);
            b=b+1;
        case 5
            npxLEDData(l).file=dataset.sourceDatasets(i,1).fileStem;
            npxLEDData(l).spiketimes=seg.spike_times_ms_rel_start(i,:);
            npxLEDData(l).gratcyclets = stimTS(i).gratcyclets;
            npxLEDData(l).Synctimestamps=TS(i);
            npxLEDData(l).timeshift=0;
            npxLEDData(l).fileID=fileID(i);
            npxLEDData(l).LEDtype=LEDtype(i);
            [visagedatafile] = uigetfile('Z:\Data\Acute\Ferrets\DataFolders\VisageMatlabData\');
            npxLEDData(l).results = load(visagedatafile);
            l=l+1;
    end
end

%% Save "allData" NPX structure
path = uigetdir('Z:\Data\Acute\Ferrets\DataFolders\NPX work\Matlab data structures\');
[datafileX, ~] = uiputfile('*.mat', 'Save As', fullfile(path, 'nameyourfile.mat'));
save(fullfile(path, datafileX),'npxTuningData','npxMseqData','npxFlashData','npxBarsData','npxLEDData','GoodUnits2','-mat')

% clear .......... before moving to next

%% BARS (M.A 01/25)
[datafile,path] = uigetfile('Z:\Data\Acute\Ferrets\DataFolders\NPX work\Matlab data structures\');
load(datafile);
binsize = 10;
dur = 0.25;
numlines = 1;
units = [0 90 180 270];

for i = 1:length(GoodUnits2)
    p = GoodUnits2(i);  % Current unit to analyze
    FRNL=[]; % To store firing rates for non-LED (NL) conditions
    % FRL=[]; % To store firing rates for LED (L) conditions
    for r = 1:length(npxBarsData)
        spikes=[]; gratts=[]; % Clear variables
        spikes = npxBarsData(r).spiketimes{1,p}; % Spike times for the current unit and trial
        spikes = spikes / 1000; % Convert spike times to seconds
        gratts = npxBarsData(r).gratcyclets; % Grating cycle times
        
        % Compute PSTH
        [psth{r} trialspx{r}] = mpsth(spikes,gratts,'pre',10,'post',1000,'binsz',binsize,'chart',2);
        %  if rem(r,2) == 0  %  r indexes all trials, alternating between non-LED (odd r) and LED (even r).
        
        % Pause for user input
        pause
        name = 'Pick 3 peak bins';
        prompt = {'peak bin 1 (msec)','peak bin 2 (msec)','peak bin 3 (msec)','window'}; % x of the peak, window of jitter is +/-
        defaultparams = {'180','10'};
        params = inputdlg(prompt,name,numlines,defaultparams);
        
        % Process the user's input
        pkbin = str2num(params{1}); % Peak bin (user input)
        pkbin2 = str2num(params{2});
        pkbin
        win = str2num(params{2}); % Window (user input)
        win = win/binsize; %this adjusts your msec window selection into appropriate index number given binsize
        
        % Define time windows for analysis
        NLspikes = psth{1,r}; % PSTH for current trial
        % NLspikes = psth{1,r-1}; % use this instead if non-LED condition are paired with LED conditions
        % Lspikes = psth{1,r}; % assumes that current trial and all subsequent even trials are LED conditions
        t1 = find(NLspikes(:,1) == pkbin); % Index for peak bin
        t2 = t1+250/binsize; % Offset by 250 ms
        t3 = t1+500/binsize; % Offset by 500 ms
        NLspikes(:,1) = [];
        % Lspikes(:,1) = [];
        
        % Compute firing rate for non-LED condition
        FRNL(r) = sum([sum(NLspikes(t1-win:t1+win)) sum(NLspikes(t2-win:t2+win)) sum(NLspikes(t3-win:t3+win))])/(win*binsize*2*3);
        % FRNL(r/2) = sum([sum(NLspikes(t1-win:t1+win)) sum(NLspikes(t2-win:t2+win)) sum(NLspikes(t3-win:t3+win))])/(win*binsize*2*3); % FRNL stored in FRNL(r/2), where r/2 maps: r=1(nLED)→FRNL(1), r=3(nLED)→FRNL(2)
        %  FRL(r/2) = sum([sum(Lspikes(t1-win:t1+win)) sum(Lspikes(t2-win:t2+win)) sum(Lspikes(t3-win:t3+win))])/(win*binsize*2*3);
    end
    % end
    
    close all
    figure
    plot(units,FRNL,'k') % FRNL in black
    % hold on
    % plot(units,FRL,'b')
    title('Firing Rates for nLED Conditions')
    xlabel('Orientation (°)')
    ylabel('Firing Rate (spikes/s)')
    
    [h1,k1] = max(FRNL); % Peak FRNL
    %[h2,k2] = max(FRL);  % Peak FRL
    FRNL(k1) = []; % Exclude peak FRNL from normalization
    % FRL(k2) = []; % Exclude peak FRL from normalization
    DSI(i,1) = units(k1); % Preferred direction NLED
    DSI(i,2) = h1 /((sum(FRNL)-h1)/(length(FRNL)-1)); % DSI for NLED
    % DSI(i,3) = units(k2); % Preferred direction LED
    % DSI(i,4) = h2/((sum(FRL)-h2/(length(FRL)-1)); % DSI for LED

end

% clear ... before moving to next section 


%% FLASH DATA (calculating Jitter/spike timing precision)

[datafile,path] = uigetfile('Z:\Data\Acute\Ferrets\DataFolders\NPX work\Matlab data structures\');
load(datafile);

name1 = 'Unit info'; 
prompt1 = {'NPX(1) or PL2(2)','struct #s','unit','AorBorC'};
defaultparams1 = {'1','1','1','1'}; %{'1','[1 2 3 4]','1','1'};
numlines = 1;
params1 = inputdlg(prompt1,name1,numlines,defaultparams1);
NPXorPL2 = str2num(params1{1});
r = str2num(params1{2}); 
unit = str2num(params1{3});
AorB = str2num(params1{4});

if NPXorPL2 == 1
    data = npxFlashData;
end

%cheat for if this is flash versus T/S file
if length(data(1).gratcyclets) > 200
    dur = 150;
else
    dur = 450;
end
spktmwin = 9;
combos = dec2bin(0:800,1) - '0';
nix = find(sum(combos,2) > 3);
combos(nix,:) = [];
singles = find(sum(combos,2) == 1);

for i = 1:length(r)
    gratts=[]; psth = []; trialspx = []; timevec = []; rastmat=[]; jit=[]; spkwin=[]; spkdist=[];
    gratts = data(r(i)).gratcyclets;
    if NPXorPL2 == 1
        spikes = data(r(i)).spiketimes{1,unit};
        spikes = spikes / 1000;
        [psth trialspx] = mpsth(spikes,gratts,'pre',0,'post',400,'chart',2);
    elseif NPXorPL2 == 2
    switch AorB
        case 1
            [psth trialspx] = mpsth(data(r(i)).unitAts(:,unit),gratts,'pre',0,'post',400,'chart',2);
        case 2
            [psth trialspx] = mpsth(data(r(i)).unitBts(:,unit),gratts,'pre',0,'post',400,'chart',2);
        case 3
            [psth trialspx] = mpsth(data(r(i)).unitCts(:,unit),gratts,'pre',0,'post',400,'chart',2);
    end
    end
    [rastmat timevec] = mraster(trialspx,0,100); 

        pause 
        name = 'Pick peak bin LED';
        prompt = {'peak bin (msec)','window (msec)','sust.add'}; % x of the peak, window of jitter is +/-
        defaultparams = {'[71]','1','10'};
        params = inputdlg(prompt,name,numlines,defaultparams);
        pkbin = str2num(params{1});
        jitwin = str2num(params{2});
        sustadd = str2num(params{3});

    Output(i,1) = pkbin;
    Output(i,2) = jitwin;
    Output(i,3) = sustadd;
    Output(i,4) = psth(pkbin,2) / length(gratts); %reliability = probability of spike in bin across trials   
    jit = psth(pkbin-jitwin:pkbin+jitwin,2);
    ft = fit((pkbin-jitwin:pkbin+jitwin)',jit,'gauss1');
    Output(i,5) = ft.c1*2; %jitter as STD of distribution of spikes around peak bin
    [a,b] = max(psth(pkbin:pkbin+10,2));
    pkbin2 = pkbin + b - 2;
    spkwin = rastmat(:,pkbin2:pkbin2+spktmwin);
    for y = 1:length(spkwin(:,1))
        for x = 1:length(combos(:,1))
        spkdist(y,x) = isequal(spkwin(y,:),combos(x,:));
        end
    end
    sumprob(i,:) = sum(spkdist,1);
end

pkbin = round(ft.b1);  
jitwin2 = round(ft.c1/2);
Onset = sum(psth(pkbin-jitwin2:pkbin+jitwin2,2))/(jitwin2*2);
Sust = sum(psth(pkbin+jitwin2*2:pkbin+jitwin2*2+sustadd,2)) / sustadd;
Output(:,6) = Onset/Sust;

% clear ... before moving to next section

%% Load "allData" NPX structure for tuning analysis

% path = uigetdir('Z:\Data\Acute\Ferrets\DataFolders\NPX work\Matlab data structures\');
% addpath(path);
[Datafile,path] = uigetfile('Z:\Data\Acute\Ferrets\DataFolders\NPX work\Matlab data structures\');  %opens GUI which allows you to choose which npxTuningDatafile to analyze
load(Datafile);

SimpleCells = ones(1,length(npxTuningData));

for r = 1:length(npxTuningData) %cycles through each file in 'npxTuningData'. Each file is from a session where one tuning parameter was varied, both without LED and with LED
    smTunA = []; histAs = []; % clears these variables each loop
    itt = str2num(char(npxTuningData(r).results.Results(5,2))); %defines intertrial time
    gratdur = str2num(char(npxTuningData(r).results.Results(4,2))); % duration of grating presentation on single trial
   % numrepeats=3 %comment out this entry and uncomment line below 
  numrepeats = round(str2num(char(npxTuningData(r).results.Results(3,2)))); %number of repeats within each session (i.e. did we step through the tuning 2 or 3 times)
    numsteps = str2num(char(npxTuningData(r).results.Results(2,2)));
    tuntype = str2num(char(npxTuningData(r).results.Results(1,2))); %defines the type of tuning (1. ori, 2. contrast, etc.). Specified during recording
    tf = str2num(char(npxTuningData(r).results.Results2(6,2))); %temporal frequency of grating. Specified during recording
    cycldur = round(1000 / tf); %duration of one cycle of sine wave underlying grating.
    cyclct = gratdur * tf; %number of cycles per grating presentation
    lessct = cyclct - 1;
    edge = (0:0.001:gratdur); % specifies boundaries of bins used for analysis (1ms bins for the duration of one stimulus presentation)
    time = (0:0.001:(cycldur/1000-0.001))'; % time in seconds grating was on screen
    C = ones(cycldur,3);
    C(:,2) = sin(2*pi*4*time);
    C(:,3) = cos(2*pi*4*time);
    gratts=[]; trialstartts=[];
    gratts = npxTuningData(r).gratcyclets;
    if length(gratts) > (numrepeats * numsteps * gratdur * tf)
        if length(gratts) - (numrepeats * numsteps * gratdur * tf) > numrepeats
            gratts(end) = [];
        end
        if numrepeats == 3
            dels = [1 (numrepeats*numsteps + 2) (2*(numrepeats*numsteps) + 3)];
        elseif numrepeats == 4
            dels = [1 (numrepeats*numsteps + 2) (2*(numrepeats*numsteps) + 3) (3*(numrepeats*numsteps) + 4)];
        end
        gratts(dels) = [];
    end
    trialstartts = gratts(1:tf:end);
    
    for x = 1:length(trialstartts) %find spike times that occured during the trial and while the grating was present
        for y = 1:length(npxTuningData(r).spiketimes)
            if ~isempty(npxTuningData(r).spiketimes{1,y})
                histtempA = zeros(1,length(edge)); ffttempA = []; XFA = []; sponttempA = []; aA = []; uA = []; spikes=[];
                spikes = npxTuningData(r).spiketimes{1,y};
                spikes = spikes / 1000;
                aA = find(spikes > trialstartts(x) & spikes < trialstartts(x) + gratdur);
                if ~isempty(aA)
                    uA = spikes(aA);
                    uA = uA - trialstartts(x);
                    smTunA(x,y) = length(uA);
                    if smTunA(x,y) > 1
                        smTunA(x,y) = length(uA) / gratdur;
                        histtempA = histc(uA, edge);
                        ffttempA = histtempA(1:cycldur);
                        for z = 1:(cyclct-1)
                            ffttempA = ffttempA + histtempA((z*cycldur+1):(cycldur*(z+1)));
                        end
                        XFA = C\ffttempA;
                        aveA(x,y) = XFA(1) * tf;
                        f1A(x,y) = sqrt(sum(XFA(2:3,:).^2,1)) * 2 * tf;
                    else
                        smTunA(x,y) = length(uA);
                        aveA(x,y) =  0;
                        f1A(x,y) = 0;
                        histtempA = zeros(1,length(edge));
                    end
                end
                sponttempA = find(spikes > (trialstartts(x) - itt/2) & spikes < (trialstartts(x) - itt/2 + 1));
                spontA(x,y) = length(sponttempA) / 1; %spont calculated from 1-second window, thus divide by 1
                histAs(y,:,x) = histtempA;
            end
        end
    end
    tempAsm=[]; tempAav=[]; tempAf1=[]; tempAsp=[];
    for a = 1:numrepeats
        tempAsm(:,:,a) = smTunA(((a-1)*numsteps + 1):(numsteps*a),:);
        tempAav(:,:,a) = aveA(((a-1)*numsteps + 1):(numsteps*a),:);
        tempAf1(:,:,a) = f1A(((a-1)*numsteps + 1):(numsteps*a),:);
        tempAsp(:,:,a) = spontA(((a-1)*numsteps + 1):(numsteps*a),:);
    end
    smTunA = mean(tempAsm,3);
    aveA = mean(tempAav,3);
    f1A = mean(tempAf1,3);
    spontA = mean(tempAsp,3);
    SterrspkA = std(tempAsm,0,3)./sqrt(numrepeats);
    histAs = sum(histAs,3);
    switch tuntype
        case 1 %ori
            npxTuningData(r).aveOri = aveA;
            npxTuningData(r).f1Ori = f1A;
            npxTuningData(r).spontOri = spontA;
            npxTuningData(r).sumOri = smTunA;
            npxTuningData(r).oriHist = histAs;
            npxTuningData(r).oriSterr = SterrspkA;
        case 2 %contrast
            npxTuningData(r).aveContrast = aveA;
            npxTuningData(r).f1Contrast = f1A;
            npxTuningData(r).spontContrast = spontA;
            npxTuningData(r).sumContrast = smTunA;
            npxTuningData(r).conHist = histAs;
            npxTuningData(r).conSterr = SterrspkA;
        case 3 %SF
            npxTuningData(r).aveSF = aveA;
            npxTuningData(r).f1SF = f1A;
            npxTuningData(r).spontSF = spontA;
            npxTuningData(r).sumSF = smTunA;
            npxTuningData(r).SFHist = histAs;
            npxTuningData(r).SFSterr = SterrspkA;
        case 4 %TF
            npxTuningData(r).aveTF = aveA;
            npxTuningData(r).f1TF = f1A;
            npxTuningData(r).spontTF = spontA;
            npxTuningData(r).sumTF = smTunA;
            npxTuningData(r).TFHist = histAs;
            npxTuningData(r).TFSterr = SterrspkA;
        case 5
            npxTuningData(r).aveSize = aveA;
            npxTuningData(r).f1Size = f1A;
            npxTuningData(r).spontSize = spontA;
            npxTuningData(r).sumSize = smTunA;
            npxTuningData(r).sizeHist = histAs;
            npxTuningData(r).sizeSterr = SterrspkA;
    end
end

save([path Datafile],'npxTuningData','npxMseqData','npxFlashData','npxBarsData','npxLEDData','GoodUnits2','-mat');

% clear

%% PLOT TUNING CURVES for NPX data

[datafile,path] = uigetfile('Z:\Data\Acute\Ferrets\DataFolders\NPX work\Matlab data structures\');
load(datafile);
name = 'Data type and structure numbers';
prompt = {'NPX(1) or PL2(2)?','NLED con sf tf size','GoodUnits'}; %{'NPX(1) or PL2(2)?','NLED ori con sf tf size','LED r vals','GoodUnits'}
numlines = 1;
defaultparams = {'1','[1 2 3 4]','[1]'}; % {'1','[1 3 5 7 0]','[2 4 6 8 0]','[1 2 3]'};
params = inputdlg(prompt,name,numlines,defaultparams);
NPXorPL2 = str2num(params{1});
NLEDrs = str2num(params{2});
%LEDrs = str2num(params{3});
GoodUnits = str2num(params{3}); %GoodUnits = str2num(params{4});


if NPXorPL2 == 1
    data = npxTuningData;
end
AUC = [];
TuningData = [];
spont = [];

% Con
units = [1,1.668100537200059,2.782559402207125,4.641588833612778,7.742636826811269,12.915496650148840,21.544346900318835,35.938136638046274,59.948425031894090,100];  %defines X axis units for contrast tuning curves File #s. If no LED file, put '0' for YLED and only use NLED.
NLED=NLEDrs(1); % NLED=NLEDrs(2);
%YLED=LEDrs(2);  % YLED=LEDrs(2);

weights = ones(1,10);
for a=1:length(GoodUnits)
    i=GoodUnits(a);
    fitRates=data(NLED).sumContrast(:,i)';
    fitSterr=data(NLED).conSterr(:,i);
    [params{a},error{a}] = fit_nakarushtsat(units,fitRates,weights,1);  % modified naka rushton fit to accomodate supersaturating CRFs (Peirce 2007)
    ConFits{a} = nakarushtsat(units,params{a});
    Powfit = fit(units',fitRates','power2');
    figure
    errorbar(units, fitRates, fitSterr, '.k');
    hold on
    plot(Powfit,'k');
    xlabel('Contrast (%)');
    ylabel('Spikes/s');
    xlim([0 100]);
    set(gca,'XScale','log');
    title(['Contrast fit for unit ', num2str(i)]);
%     hold on
%     if YLED~=0
%         fitRatesYLED=data(YLED).sumContrast(:,i)';
%         fitSterrYLED=data(YLED).conSterr(:,i);
%         [paramsYLED{a},errorYLED{a}] = fit_nakarushtsat(units,fitRatesYLED,weights,1);  % modified naka rushton fit to accomodate supersaturating CRFs (Peirce 2007)
%         ConFitsYLED{a} = nakarushtsat(units,paramsYLED{a});
%         PowfitYLED = fit(units',fitRatesYLED','power2');
%         errorbar(units, fitRatesYLED, fitSterrYLED, '.b');
%         hold on
%         plot(PowfitYLED,'b');
%     end
    
    name = 'Good Curves?';
    prompt = {'Good Curve No LED? No = 0, Yes = 1'}; %{'Good Curve No LED? No = 0, Yes = 1','Good Curve w/ LED? No = 0, Yes = 1'}
    numlines = 1;
    defaultparams = {'1'}; %{'1','1'}
    params = inputdlg(prompt,name,numlines,defaultparams);
    goodcurveNLED = (str2double(params{1}));
%     goodcurveYLED = (str2double(params{2}));
    if goodcurveNLED > 0
        set(figure(1),'Visible','on');
        [XNLED,YNLED] = ginput(2);
        temp = (YNLED(2) - YNLED(1))/2 + YNLED(1);
        x=[];
        x = feval(Powfit,[XNLED(1):XNLED(2)]);
        TuningData(a,1) = mean(find(x>temp-0.1 & x <temp+0.1));
    else
        TuningData(a,1) = 0;
    end
%     if goodcurveYLED > 0
%         set(figure(1),'Visible','on');
%         [XYLED,YYLED] = ginput(2);
%         temp = (YYLED(2) - YYLED(1))/2 + YYLED(1);
%         x=[];
%         x = feval(PowfitYLED,[XYLED(1):XYLED(2)]);
%         TuningData(a,2) = mean(find(x>temp-0.1 & x <temp+0.1));
%     else
%         TuningData(a,2) = 0;
%     end
    spontC(:,1) = data(NLED).spontContrast(:,i);
%     spontC(:,2) = data(YLED).spontContrast(:,i);
    spont = cat(1,spont,spontC);
%     close figure 1
end

%SF
units=[0.010000000000000,0.175555555555556,0.341111111111111,0.506666666666667,0.672222222222222,0.837777777777778,1.003333333333333,1.168888888888889,1.334444444444445,1.500000000000000];
NLED=NLEDrs(2); % NLED=NLEDrs(3);
% YLED=LEDrs(3);  % YLED=LEDrs(3);
for a=1:length(GoodUnits)
    i=GoodUnits(a);
    fitRates=data(NLED).sumSF(:,i)';
    fitSterr=data(NLED).SFSterr(:,i);
    [P{a},SFFits{a}] = FitDifOfGaus(units,fitRates,0,3); % FitDifOfGaus found in vnl-tools GitHub.
    SFFit.fits{1,1} = SFFits;
    SFFit.P{1,1} = P;
    SFFit.rates{1,1} = fitRates;
    
    figure
    D = interp(units,2);
    E = cell2mat(SFFits);
    F = interp(E,2);
    errorbar(units, fitRates, fitSterr, '.k');
    hold on
    plot(D, F, 'k');
    xlabel('Cyles/Deg');
    ylabel('Spikes/s');
    xlim([0.05 max(units)]);
    set(gca,'XScale','log');
    title(['Spatial Frequency for Unit ', num2str(i)]);
%     hold on
%     if YLED~=0
%         fitRatesYLED=data(YLED).sumSF(:,i)';
%         fitSterrYLED=data(YLED).SFSterr(:,i);
%         [PYLED{a},SFFitsYLED{a}] = FitDifOfGaus(units,fitRatesYLED,0,3); % FitDifOfGaus found in vnl-tools GitHub.
%         SFFitYLED.fits{1,1} = SFFitsYLED;
%         SFFitYLED.P{1,1} = PYLED;
%         SFFitYLED.rates{1,1} = fitRatesYLED;
%         E2 = cell2mat(SFFitsYLED);
%         F2 = interp(E2, 2);
%         errorbar(units, fitRatesYLED, fitSterrYLED, '.b');
%         hold on
%         plot(D,F2, 'b');
%     end
    
    name = 'Good Curves?';
    prompt = {'Good Curve No LED? No = 0, Yes = 1'};%{'Good Curve No LED? No = 0, Yes = 1','Good Curve w/ LED? No = 0, Yes = 1'}
    numlines = 1;
    defaultparams = {'1'}; %{'1','1'}
    params = inputdlg(prompt,name,numlines,defaultparams);
    goodcurveNLED = (str2double(params{1}));
    %goodcurveYLED = (str2double(params{2}));
    if goodcurveNLED > 0
        set(figure(1),'Visible','on');
        [XNLED,YNLED] = ginput(1); %[XYLED,YYLED] = ginput(1);
        TuningData(a,2) = XNLED; %TuningData(a,5) = XYLED;
        MaxEvoked(1,1) = YNLED;  %MaxEvoked(1,1) = YYLED;
    else
        TuningData(a,2) = 0; %TuningData(a,5) = 0;
        MaxEvoked(1,1) = 0;
    end
    AUC(a,1) = sum(F-min(F));
%     AUC(a,2) = sum(F2-min(F2)); %AUC(a,2) = sum(F2-min(F2));
    spontS(:,1) = data(NLED).spontSF(:,i);
%     spontS(:,2) = data(YLED).spontSF(:,i);
    spont = cat(1,spont,spontS);
%     if goodcurveYLED > 0
%         set(figure(1),'Visible','on');
%         [XYLED,YYLED] = ginput(1);
%         TuningData(a,6) = XYLED;
%         MaxEvoked(1,2) = YYLED;
%     else
%         TuningData(a,6) = 0;
%         MaxEvoked(1,2) = 0;
%     end
%     close figure 1
end
 
% %TF
units=[1.0000,1.4678,2.1544,3.1623,4.6416,6.8129,10.0000,14.6780,21.5443,31.6228];
NLED=NLEDrs(3); % NLED=NLEDrs(4);
%YLED=LEDrs(4);  % YLED=LEDrs(4);
for a=1:length(GoodUnits)
    i=GoodUnits(a);
    fitRates=data(NLED).sumTF(:,i)';
    fitSterr=data(NLED).TFSterr(:,i);
    [P{a},TFFits{a}] = FitDifOfGaus(units,fitRates,0,3); % FitDifOfGaus found in vnl-tools GitHub.
    TFFit.fits{1,1} = TFFits;
    TFFit.P{1,1} = P;
    TFFit.rates{1,1} = fitRates;
    
    figure
    A = interp(units,3);
    B = cell2mat(TFFits);
    C = interp(B,3);
    errorbar(units, fitRates, fitSterr, '.k');
    hold on
    plot(A, C, 'k')
    xlabel('Hz');
    ylabel('Spikes/s');
    xlim([0.05 max(units)+2]);
    set(gca,'XScale','log');
    title(['Temporal Frequency for Unit ', num2str(i)]);
%     hold on
%     if YLED~=0
%         fitRatesYLED=data(YLED).sumTF(:,i)';
%         fitSterrYLED=data(YLED).TFSterr(:,i);
%         [PYLED{a},TFFitsYLED{a}] = FitDifOfGaus(units,fitRatesYLED,0,3); % FitDifOfGaus found in vnl-tools GitHub.
%         TFFitYLED.fits{1,1} = TFFitsYLED;
%         TFFitYLED.P{1,1} = PYLED;
%         TFFitYLED.rates{1,1} = fitRatesYLED;
%         B2 = cell2mat(TFFitsYLED);
%         C2 = interp(B2, 3);
%         errorbar(units, fitRatesYLED, fitSterrYLED, '.b');
%         hold on
%         plot(A, C2, 'b')
%     end
    
    name = 'Good Curves?';
    prompt = {'Good Curve No LED? No = 0, Yes = 1'}; %{'Good Curve No LED? No = 0, Yes = 1','Good Curve w/ LED? No = 0, Yes = 1'}
    numlines = 1;
    defaultparams = {'1'}; %{'1','1'}
    params = inputdlg(prompt,name,numlines,defaultparams);
    goodcurveNLED = (str2double(params{1}));
%     goodcurveYLED = (str2double(params{2}));
    if goodcurveNLED > 0
        set(figure(1),'Visible','on'); %calls figure 3.
        [XNLED,YNLED] = ginput(2);
        TuningData(a,3) = XNLED(1); %TuningData(a,7) = XNLED(1);
        TuningData(a,4)= (XNLED(2)- XNLED(1))/2 + XNLED(1); %!!T50NLED, updated 4/8/23 SM!! %%TuningData(a,8)= (XNLED(2)- XNLED(1))/2 + XNLED(1);
        MaxEvoked(2,1) = YNLED(1);
    else
        TuningData(a,3) = 0;
        TuningData(a,4) = 0;
        MaxEvoked(2,1) = 0;
    end
%     if goodcurveYLED > 0
%         set(figure(1),'Visible','on');
%         [XYLED,YYLED] = ginput(2);
%         TuningData(a,9) = XYLED(1);
%         TuningData(a,10)= (XYLED(2)- XYLED(1))/2 + XYLED(1); %T50YLED
%         MaxEvoked(2,2) = YYLED(1);
%     else
%         TuningData(a,9) = 0;
%         TuningData(a,10) = 0;
%         MaxEvoked(2,2) = 0;
%     end
    AUC(a,2) = sum(C-min(C)); %AUC(a,3) = sum(C-min(C)); 
%     AUC(a,4) = sum(C2-min(C2));
%     close figure 1
    spontT(:,1) = data(NLED).spontTF(:,i);
%     spontT(:,2) = data(YLED).spontTF(:,i);
    spont = cat(1,spont,spontT);
end

%Size
units=[0.316227766016838,0.476187266300854,0.717060097040961,1.079775162327710,1.625964693881482,2.448436746822227,3.686945064519577,5.551935914386210,8.360306936514643,12.589254117941675];
NLED=NLEDrs(4); % NLED=NLEDrs(5);
% YLED=LEDrs(5);  % YLED=LEDrs(5);
if NLED ~= 0
    for a=1:length(GoodUnits)
        i=GoodUnits(a);
        fitRates=data(NLED).sumSize(:,i)';
        fitSterr=data(NLED).sizeSterr(:,i);
        [P{a},RFSizeFits{a}] = FitDifOfGaus(units,fitRates,1,1); % FitRatOfGausInt found in vnl-tools GitHub.
        
        figure
        K = interp(units,1);
        L = cell2mat(RFSizeFits);
        M = interp(L,1);
        errorbar(units, fitRates, fitSterr, '.k')
        hold on
        plot(K, M, 'k');
        hold on
        xlabel('Deg')
        ylabel('Spikes/sec')
        title(['Size Fit for Unit ', num2str(i)])
        xlim([.05 max(units)+2])
        set(gca,'XScale','log');
%         hold on
%         if YLED~=0
%             i=GoodUnits(a);
%             fitRatesYLED=data(YLED).sumSize(:,i)';
%             fitSterrYLED=data(YLED).sizeSterr(:,i);
%             [PYLED{a},RFSizeFitsYLED{a}] = FitDifOfGaus(units,fitRatesYLED,1,1); % FitRatOfGausInt found in vnl-tools GitHub.
%             L2 = cell2mat(RFSizeFitsYLED);
%             M2 = interp(L2,1);
%             errorbar(units, fitRatesYLED, fitSterrYLED, '.b')
%             hold on
%             plot(K, M2, 'b');
%         end
        
        name = 'Good Curves?';  %input GUI allows user to decide if tuning metrics are worth calculating, and if there is a CRF present
        prompt = {'Good Curve NLED? No = 0, Yes = 1','CRF present No LED? No = 0, Yes = 1'};%{'Good Curve NLED? No = 0, Yes = 1','Good Curve YLED? No = 0, Yes = 1','CRF present No LED? No = 0, Yes = 1','CRF present w/ LED? No = 0, Yes = 1'}
        numlines = 1;
        defaultparams = {'1','1'}; %{'1','1','1','1'};
        params = inputdlg(prompt,name,numlines,defaultparams);
        goodcurveNLED = (str2double(params{1}));
%         goodcurveYLED = (str2double(params{2}));
        CRFpresentNLED = (str2double(params{2}));   %CRFpresentNLED = (str2double(params{3}));
%         CRFpresentYLED = (str2double(params{4}));
        if goodcurveNLED > 0
            if CRFpresentNLED > 0
                set(figure(1),'Visible','on'); %calls figure 4.
                [XNLED,YNLED] = ginput(3);
                CRFNLED = XNLED(2); %Preferred size
                MaxCRFNLED = YNLED(2); %Magnitude
                baselineFR = YNLED(1); %baseline firing rate
                R = MaxCRFNLED - baselineFR;
                x = find(K>XNLED(3));
                S = mean(M(x)) - baselineFR;
                SSINLED = (R - S)/(R + S);
                TuningData(a,5) = CRFNLED;  %TuningData(a,11) = CRFNLED;
                TuningData(a,6) = SSINLED;  %TuningData(a,12) = SSINLED;
                MaxEvoked(3,1) = YNLED(2);
            else
                set(figure(1),'Visible','on'); %calls figure 4.
                [XNLED,YNLED] = ginput(1);
                CRFNLED = XNLED(1);
                SSINLED = 0;
                TuningData(a,5)= CRFNLED;   %TuningData(a,11)= CRFNLED;
                TuningData(a,6)= SSINLED;   %TuningData(a,12)= SSINLED;
                MaxEvoked(3,1) = 0;
            end
        end
%         if goodcurveYLED > 0
%             if CRFpresentYLED > 0
%                 set(figure(1),'Visible','on'); %calls figure 4.
%                 [XYLED,YYLED] = ginput(3);
%                 CRFYLED = XYLED(2); %Preferred size
%                 MaxCRFYLED = YYLED(2); %Magnitude
%                 baselineFR = YYLED(1); %baseline firing rate
%                 R2 = MaxCRFYLED - baselineFR;
%                 x2 = find(K>XNLED(3));
%                 S2 = mean(M2(x2)) - baselineFR;
%                 SSIYLED = (R2 - S2)/(R2 + S2);
%                 TuningData(a,13) = CRFYLED;
%                 TuningData(a,14) = SSIYLED;
%                 MaxEvoked(3,2) = YYLED(2);
%             else
%                 set(figure(1),'Visible','on'); %calls figure 4.
%                 [XYLED,YYLED] = ginput(1);
%                 CRFYLED = XYLED(1);
%                 SSIYLED = 0;
%                 TuningData(a,13)= CRFYLED;
%                 TuningData(a,14)= SSIYLED;
%                 MaxEvoked(3,2) = 0;
%             end
%         end
%         close figure 1
        spontZ(:,1) = data(NLED).spontSize(:,i);
%         spontZ(:,2) = data(YLED).spontSize(:,i);
        spont = cat(1,spont,spontZ);
    end
end

SpontData(1,1) = mean(spont); %SpontData(1,1:2) = mean(spont);
SpontData(1,2) = std(spont,0,1)/sqrt(length(spont(:,1))-1); %SpontData(1,3:4) = std(spont,0,1)/sqrt(length(spont(:,1))-1);
SpontData = SpontData([1 2]);  %SpontData = SpontData([1 3 2 4]);
EvokedData = mean(MaxEvoked);
FinalOutput = cat(2,TuningData,EvokedData,SpontData,AUC);


% % Ori (use if not recording from LGN; move up before evaluating Con data)
% units=[-108,-72,-36,0,36,72,108,144,180,216];
% NLED=NLEDrs(1);
% YLED=LEDrs(1);
% %Not sure if you want to include Ori or not. Mike's code used double von
% %mises fit.
% FitOri=1;
% if NLED~=0
%     for a=1:length(GoodUnits)
%         i=GoodUnits(a);
%         fitRates=data(NLED).sumOri(:,i)';
%         fitSterr=data(NLED).oriSterr(:,i);
%         [P{a},OriFits{a}] = FitDoubleVonMises(units,fitRates,3); % Mike used FitDoubleVonMises found in vnl-tools GitHub.
%         OriFit.fits{1,1} = OriFits;
%         OriFit.P{1,1} = P;
%         OriFit.rates{1,1} = fitRates;
%
%         figure
%         errorbar(units, fitRates, fitSterr, '.k');
%         hold on
%         plot(units, OriFit.fits{a}{a}, 'k');
%         xlabel('Ori (deg)');
%         ylabel('Spikes/s');
%         xlim([min(units)-2 max(units)+2]);
%         title(['Orientation for Unit ', num2str(i)]);
%         hold on
%         if YLED~=0
%             fitRatesYLED=data(YLED).sumOri(:,i)';
%             fitSterrYLED=data(YLED).oriSterr(:,i);
%             [PYLED{a},OriFitsYLED{a}] = FitDoubleVonMises(units,fitRatesYLED,3);% FitDoubleVonMises found in vnl-tools GitHub.
%             OriFitYLED.fits{1,1} = OriFitsYLED;
%             OriFitYLED.P{1,1} = PYLED;
%             OriFitYLED.rates{1,1} = fitRatesYLED;
%             errorbar(units, fitRatesYLED, fitSterrYLED, '.b');
%             hold on
%             plot(units, OriFitYLED.fits{a}{a}, 'b');
%         end
%
%     name = 'Good Curves?';  %input GUI allows user to specify if tuning metrics are worth calculating.
%     prompt = {'Good Curve No LED? No = 0, Yes = 1','Good Curve w/ LED? No = 0, Yes = 1'};
%     numlines = 1;
%     defaultparams = {'1','1'};
%     params = inputdlg(prompt,name,numlines,defaultparams);
%     goodcurveNLED = (str2double(params{1}));
%     goodcurveYLED = (str2double(params{2}));
%     if goodcurveNLED > 0
%         set(figure(1),'Visible','on');
%         [XNLED,YNLED] = ginput(2);
%         temp = (YNLED(2) - YNLED(1))/2 + YNLED(1);
%         x=[];
%         x = find(cell2mat(OriFits) > temp);
%         TuningData(a,3) = (units(x(2)) - units(x(1)))/2;
% %         %%Area Under the Curve
% %         con = feval(Powfit,[units]);
% %         conLED = feval(PowfitYLED,[units]);
% %         AUC(a,1) = sum(con-min(con));
% %         AUC(a,2) = sum(conLED-min(conLED));
%     else
%         TuningData(a,3) = 0;
%     end
%     if goodcurveYLED > 0
%         set(figure(1),'Visible','on');
%         [XYLED,YYLED] = ginput(2);
%         temp = (YYLED(2) - YYLED(1))/2 + YYLED(1);
%         x=[];
%         x = find(cell2mat(OriFitsYLED) > temp);
%         TuningData(a,4) = (units(x(2)) - units(x(1)))/2;
%     else
%         TuningData(a,4) = 0;
%     end
%     close figure 1
%     end
% end
